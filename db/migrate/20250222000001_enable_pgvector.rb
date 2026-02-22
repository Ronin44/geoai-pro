class EnablePgvector < ActiveRecord::Migration[7.2]
  def up
    execute "CREATE EXTENSION IF NOT EXISTS vector"
  rescue StandardError => e
    puts "⚠️  pgvector extension not available: #{e.message}"
    puts "Continuing without vector extension..."
    # Rollback the failed transaction
    execute "ROLLBACK"
    execute "BEGIN"
  end

  def down
    execute "DROP EXTENSION IF EXISTS vector"
  rescue StandardError
    # Ignore errors on rollback
  end
end
