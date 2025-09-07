require_relative "../test_helper"

# Unit Test for SemanticLogger::Appender::Rollbar
module Appender
  class RollbarTest < Minitest::Test
    describe SemanticLogger::Appender::Rollbar do
      let(:appender) { SemanticLogger::Appender::Rollbar.new(level: :info) }
      let(:log_message) { "AppenderRollbarTest log message" }

      SemanticLogger::LEVELS.each do |level|
        it "sends #{level} message" do
          captured = nil
          ::Rollbar.stub(:log, lambda { |*args|
            captured = args
          }) do
            appender.send(level, log_message)
          end

          if %i[trace debug].include?(level)
            assert_nil captured
          else
            assert captured.is_a?(Array)
            # args: level_string, message, payload
            level_str, message, payload = captured
            assert_equal appender.send(:log_level, level), level_str
            assert_equal log_message, message
            assert payload.is_a?(Hash)
          end
        end

        it "sends #{level} custom attributes" do
          captured = nil
          ::Rollbar.stub(:log, lambda { |*args|
            captured = args
          }) do
            appender.send(level, log_message, key1: 1, key2: "a")
          end

          if %i[trace debug].include?(level)
            assert_nil captured
          else
            _level_str, _message, payload = captured
            # payload should include the payload hash under :payload (Raw formatter)
            assert payload.is_a?(Hash), payload.inspect
            assert payload[:payload], payload
            assert_equal 1, payload[:payload][:key1], payload
            assert_equal "a", payload[:payload][:key2], payload
          end
        end

        it "sends #{level} exceptions" do
          error = RuntimeError.new("Hello World")
          captured = nil
          ::Rollbar.stub(:log, lambda { |*args|
            captured = args
          }) do
            appender.send(level, log_message, error)
          end

          if %i[trace debug].include?(level)
            assert_nil captured
          else
            level_str, exc, payload = captured
            assert_equal error.class.to_s, exc.class.to_s
            assert_equal error.message, exc.message
            assert_equal log_message, payload[:message], payload
          end
        end

        it "does not send metric only notifications" do
          captured = nil
          ::Rollbar.stub(:log, lambda { |*args|
            captured = args
          }) do
            appender.debug metric: "my/custom/metric", payload: {hello: :world}
          end
          assert_nil captured
        end
      end
    end
  end
end

