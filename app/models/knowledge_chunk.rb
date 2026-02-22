class KnowledgeChunk < ApplicationRecord
  validates :content, presence: true
  validates :category, presence: true, inclusion: { in: %w[expert_tips geo_rules best_practices] }
  validates :embedding, presence: true

  scope :by_category, ->(category) { where(category: category) }
  scope :expert_tips, -> { where(category: 'expert_tips') }
  scope :geo_rules, -> { where(category: 'geo_rules') }

  # Vector search using pgvector
  def self.nearest_neighbors(embedding, limit: 5)
    select("*, embedding <=> '#{embedding}' as distance")
      .order("embedding <=> '#{embedding}'")
      .limit(limit)
  end

  def self.similar_to(text_embedding, threshold: 0.7, limit: 5)
    nearest_neighbors(text_embedding, limit: limit)
      .select { |chunk| 1 - chunk.distance < threshold }
  end
end
