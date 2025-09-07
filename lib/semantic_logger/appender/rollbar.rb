begin
  require "rollbar"
rescue LoadError
  raise LoadError, 'Gem rollbar is required for logging purposes. Please add the gem "rollbar" to your Gemfile.'
end

# Send log messages to Rollbar
#
# Example:
#   SemanticLogger.add_appender(appender: :rollbar)
#
module SemanticLogger
  module Appender
    class Rollbar < SemanticLogger::Subscriber
      # Create Rollbar Error / Exception Appender
      #
      # Parameters
      #   level: [:trace | :debug | :info | :warn | :error | :fatal]
      #     Override the log level for this appender.
      #     Default: :error
      #
      #   formatter: [Object|Proc]
      #     An instance of a class that implements #call, or a Proc to be used to format
      #     the output from this appender
      #     Default: Use the built-in formatter (See: #call)
      #
      #   filter: [Regexp|Proc]
      #     RegExp: Only include log messages where the class name matches the supplied.
      #     regular expression. All other messages will be ignored.
      #     Proc: Only include log messages where the supplied Proc returns true
      #           The Proc must return true or false.
      def initialize(level: :error, **args, &block)
        # Replace the Rollbar logger so that we can identify its log messages and not forward them to Rollbar
        ::Rollbar.configure { |config| config.logger = SemanticLogger[Rollbar] }

        super
      end

      # Returns [Hash] of parameters to send to Rollbar.
      def call(log, logger)
        hash = SemanticLogger::Formatters::Raw.new.call(log, logger)
        hash.delete(:message) if hash[:exception] && (hash[:message] == hash[:exception][:message])
        hash.delete(:time)
        hash.delete(:level_index)
        hash.delete(:exception)
        hash[:file] = "#{hash[:file]}:#{hash.delete(:line)}" if hash.key?(:file)
        hash
      end

      def log(log)
        # Ignore logs coming from Rollbar itself
        return false if log.name == "Rollbar"

        exception = extract_exception(log)
        payload   = formatter.call(log, self)
        # Rollbar supports: error, warning or info (and debug/critical). Map semantic logger levels
        level_str = log_level(log.level)

        # Use Rollbar.log which accepts a level string
        if log.exception
          ::Rollbar.log(level_str, exception, payload)
        else
          ::Rollbar.log(level_str, payload[:message], payload)
        end

        true
      end

      private

      def extract_exception(log)
        if log.exception
          # Manually constructed Exception, without a backtrace.
          log.exception.set_backtrace(log.backtrace) if !log.exception.backtrace && log.backtrace
          return log.exception
        end

        error = RuntimeError.new(log.message)
        error.set_backtrace(log.backtrace) if log.backtrace
        error
      end

      # Map semantic logger levels to Rollbar level strings
      def log_level(level)
        case level
        when :fatal
          'critical'
        when :error
          "error"
        when :warn
          "warning"
        when :debug, :trace
          "debug"
        else
          "info"
        end
      end

      # Use Raw Formatter by default
      def default_formatter
        SemanticLogger::Formatters::Raw.new
      end
    end
  end
end

