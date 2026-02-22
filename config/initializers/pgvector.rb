require 'pgvector'

# Enable pgvector extension for ActiveRecord
Rails.application.config.after_initialize do
  if defined?(ActiveRecord::ConnectionAdapters::PostgreSQLAdapter)
    ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.class_eval do
      def supports_extensions?
        true
      end
    end
  end
end
