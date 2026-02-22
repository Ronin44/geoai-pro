class CreateKnowledgeChunks < ActiveRecord::Migration[7.2]
  def change
    create_table :knowledge_chunks do |t|
      t.text :content, null: false
      # Use vector type for pgvector extension (1536 dimensions for text-embedding-3-small)
      t.column :embedding, "vector(1536)"
      t.string :category, null: false
      t.string :source
      t.jsonb :metadata, default: {}

      t.timestamps
    end

    add_index :knowledge_chunks, :category
    add_index :knowledge_chunks, :metadata, using: :gin
    
    # HNSW index for fast vector search
    execute <<-SQL
      CREATE INDEX index_knowledge_chunks_on_embedding_hnsw 
      ON knowledge_chunks 
      USING hnsw (embedding vector_cosine_ops);
    SQL
  end
end
