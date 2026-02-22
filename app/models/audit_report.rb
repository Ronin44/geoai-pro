class AuditReport < ApplicationRecord
  belongs_to :user
  belongs_to :location

  validates :overall_score, presence: true, numericality: { 
    greater_than_or_equal_to: 0, 
    less_than_or_equal_to: 100 
  }
  validates :status, presence: true, inclusion: { in: %w[pending processing completed failed] }

  enum :status, {
    pending: 'pending',
    processing: 'processing',
    completed: 'completed',
    failed: 'failed'
  }

  scope :recent, -> { order(created_at: :desc) }
  scope :completed, -> { where(status: 'completed') }

  # Serialize array fields from JSON strings
  def positives
    parse_array_field(read_attribute(:positives))
  end

  def negatives
    parse_array_field(read_attribute(:negatives))
  end

  def action_plan
    parse_array_field(read_attribute(:action_plan))
  end

  # Score breakdown structure:
  # {
  #   reviews_score: 0-30,
  #   description_score: 0-30,
  #   visuals_score: 0-40,
  #   total: 0-100
  # }
  def score_breakdown
    super || {}
  end

  # Recommendations structure:
  # {
  #   critical: [...],
  #   seo_optimization: [...],
  #   visual_strategy: [...]
  # }
  def recommendations
    super || {}
  end

  def critical_issues
    recommendations['critical'] || []
  end

  def seo_recommendations
    recommendations['seo_optimization'] || []
  end

  def visual_recommendations
    recommendations['visual_strategy'] || []
  end

  def health_status
    case overall_score
    when 80..100 then 'excellent'
    when 60..79 then 'good'
    when 40..59 then 'needs_improvement'
    else 'critical'
    end
  end

  def health_color
    case health_status
    when 'excellent' then 'green'
    when 'good' then 'blue'
    when 'needs_improvement' then 'yellow'
    else 'red'
    end
  end

  private

  def parse_array_field(value)
    return [] if value.nil? || value.empty?
    return value if value.is_a?(Array)
    return JSON.parse(value) if value.is_a?(String)
    []
  rescue JSON::ParserError
    []
  end
end
