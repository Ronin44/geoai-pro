module Ai
  class SearchService
    DEFAULT_LIMIT = 5
    DEFAULT_THRESHOLD = 0.7

    def initialize
      @embeddings_service = Ai::EmbeddingsService.new
    end

    # Search for relevant knowledge chunks based on query
    def search(query, category: nil, limit: DEFAULT_LIMIT, threshold: DEFAULT_THRESHOLD)
      return [] if query.blank?

      # Generate embedding for the query
      query_embedding = @embeddings_service.generate_embedding(query)
      return [] if query_embedding.blank?

      # Build the search scope
      scope = KnowledgeChunk.all
      scope = scope.by_category(category) if category.present?

      # Perform vector search using pgvector
      vector_str = pg_vector_string(query_embedding)
      results = scope
        .select(Arel.sql("*, embedding <=> '#{vector_str}' as distance"))
        .order(Arel.sql("embedding <=> '#{vector_str}'"))
        .limit(limit * 2) # Fetch more to filter by threshold

      # Filter by similarity threshold and format results
      results.map do |chunk|
        similarity = 1 - chunk.distance.to_f
        next if similarity < threshold

        {
          chunk: chunk,
          similarity: similarity,
          content: chunk.content,
          category: chunk.category
        }
      end.compact.first(limit)
    end

    # Search for expert tips specifically
    def search_expert_tips(query, limit: DEFAULT_LIMIT)
      search(query, category: 'expert_tips', limit: limit)
    end

    # Search for geo rules specifically
    def search_geo_rules(query, limit: DEFAULT_LIMIT)
      search(query, category: 'geo_rules', limit: limit)
    end

    # Find similar content to a given location data
    def find_similar_to_location(location_data, limit: DEFAULT_LIMIT)
      query = build_location_query(location_data)
      search(query, limit: limit)
    end

    # Hybrid search: combine vector similarity with keyword matching
    def hybrid_search(query, keywords: [], limit: DEFAULT_LIMIT)
      vector_results = search(query, limit: limit * 2)
      
      return vector_results if keywords.blank?

      # Boost results that contain keywords
      keyword_pattern = keywords.map { |k| Regexp.escape(k) }.join('|')
      regex = Regexp.new(keyword_pattern, Regexp::IGNORECASE)

      vector_results.sort_by do |result|
        keyword_boost = result[:content].match?(regex) ? 0.1 : 0
        result[:similarity] + keyword_boost
      end.reverse.first(limit)
    end

    private

    def pg_vector_string(embedding)
      "[#{embedding.join(',')}]"
    end

    def build_location_query(location_data)
      parts = []
      parts << location_data[:name] if location_data[:name].present?
      parts << location_data[:category] if location_data[:category].present?
      parts << location_data[:description] if location_data[:description].present?
      
      parts.join(" ")
    end
  end
end
