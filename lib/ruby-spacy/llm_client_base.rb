# frozen_string_literal: true

require "net/http"
require "openssl"
require "time"
require "uri"
require "json"

module Spacy
  # Shared HTTP layer for LLM API clients ({OpenAIClient}, {AnthropicClient}).
  # Implements JSON POST requests with retry on rate limits (429/529) and
  # transient network errors, using only net/http (no external dependencies).
  class LLMClientBase
    # Default request timeout in seconds
    DEFAULT_TIMEOUT = 120
    # Maximum number of retries for rate-limited requests and network errors
    MAX_RETRIES = 3
    # Base delay in seconds for exponential backoff between retries
    BASE_RETRY_DELAY = 1
    # Default cap on the tokens a response may generate. Reasoning models count
    # their reasoning toward it, so it leaves room beyond the visible answer;
    # only the tokens actually generated are billed
    DEFAULT_MAX_TOKENS = 4000
    # Longest wait in seconds before a retry, whatever the server asks for
    MAX_RETRY_DELAY = 60
    # Shortest access token masked in error messages. Shorter values are
    # placeholders for local servers (e.g. "ollama"), and masking them would
    # garble messages that mention the same word
    MIN_REDACTED_LENGTH = 8
    # What a masked access token reads as
    REDACTED = "[REDACTED]"

    # Raised when an LLM API request fails after retries; carries the HTTP
    # status code and the parsed response body when available.
    class APIError < StandardError
      attr_reader :status_code, :response_body

      def initialize(message, status_code: nil, response_body: nil)
        @status_code = status_code
        @response_body = response_body
        super(message)
      end
    end

    def initialize(base_url:, access_token: nil, timeout: DEFAULT_TIMEOUT)
      @base_url = base_url.sub(%r{/\z}, "")
      @access_token = access_token
      @timeout = timeout
    end

    # Shows only the scheme, host, and port requests go to. The API key, and
    # any credentials or tokens in the userinfo or path of +base_url+, are
    # left out so that they cannot end up in logs or error reports.
    # @return [String]
    def inspect
      uri = URI.parse(@base_url)
      "#<#{self.class} endpoint=#{"#{uri.scheme}://#{uri.host}:#{uri.port}".inspect}>"
    rescue URI::InvalidURIError
      "#<#{self.class}>"
    end

    private

    # Subclasses provide authentication and API-specific headers.
    # @return [Hash{String => String}]
    def request_headers
      {}
    end

    # Creates a certificate store with system CA certificates but without CRL checking.
    # This avoids "unable to get certificate CRL" errors on some systems.
    def default_cert_store
      store = OpenSSL::X509::Store.new
      store.set_default_paths
      store
    end

    def post(path, body)
      uri = URI.parse("#{@base_url}#{path}")
      retries = 0

      loop do
        begin
          http = Net::HTTP.new(uri.host, uri.port)
          if uri.scheme == "https"
            http.use_ssl = true
            http.verify_mode = OpenSSL::SSL::VERIFY_PEER
            http.cert_store = default_cert_store
          end
          http.open_timeout = @timeout
          http.read_timeout = @timeout

          request = Net::HTTP::Post.new(uri.request_uri)
          request["Content-Type"] = "application/json"
          request_headers.each { |key, value| request[key] = value }
          request.body = body.to_json

          response = http.request(request)

          # Handle rate limiting (429) and overload (529) before general response handling
          if [429, 529].include?(response.code.to_i)
            retries += 1
            if retries <= MAX_RETRIES
              sleep retry_delay(retries, response["Retry-After"])
              next
            end
            raise api_error("Rate limited after #{MAX_RETRIES} retries", response.code.to_i, response.body)
          end

          return handle_response(response)
        rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED, Errno::ECONNRESET, SocketError => e
          retries += 1
          if retries <= MAX_RETRIES
            sleep retry_delay(retries)
            next
          end
          raise APIError.new("Network error after #{MAX_RETRIES} retries: #{e.message}")
        end
      end
    end

    # Seconds to wait before the given retry: what the server asked for in
    # Retry-After (seconds or an HTTP date) when it did, exponential backoff
    # otherwise, and never longer than MAX_RETRY_DELAY.
    def retry_delay(retries, retry_after = nil)
      delay = retry_after_seconds(retry_after) || (BASE_RETRY_DELAY * (2**(retries - 1)) + rand * 0.5)
      delay.clamp(0, MAX_RETRY_DELAY)
    end

    def retry_after_seconds(value)
      return nil if value.nil?

      # delay-seconds is a non-negative decimal integer (RFC 9110)
      return value.to_i if value.match?(/\A\d+\z/)

      Time.httpdate(value) - Time.now
    rescue ArgumentError
      nil
    end

    # An APIError whose message and response body carry no access token, since
    # an endpoint may echo the key it was sent (e.g. in an authentication error)
    def api_error(message, status_code, response_body)
      APIError.new(redact(message), status_code: status_code, response_body: redact(response_body))
    end

    def redact(value)
      return value if @access_token.nil? || @access_token.length < MIN_REDACTED_LENGTH

      case value
      when String then value.gsub(@access_token, REDACTED)
      when Hash then value.transform_values { |v| redact(v) }
      when Array then value.map { |v| redact(v) }
      else value
      end
    end

    def handle_response(response)
      body = JSON.parse(response.body)

      case response.code.to_i
      when 200
        body
      when 400..499
        error_message = body.dig("error", "message") || "Client error"
        raise api_error(error_message, response.code.to_i, body)
      when 500..599
        error_message = body.dig("error", "message") || "Server error"
        raise api_error(error_message, response.code.to_i, body)
      else
        raise api_error("Unexpected response: #{response.code}", response.code.to_i, body)
      end
    rescue JSON::ParserError
      raise api_error("Invalid JSON response", response.code.to_i, response.body)
    end
  end
end
