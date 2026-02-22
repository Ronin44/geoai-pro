class Location < ApplicationRecord
  belongs_to :user
  has_many :audit_reports, dependent: :destroy
  has_many :reviews, dependent: :destroy

  validates :name, presence: true
  validates :address, presence: true

  scope :by_score, -> { order(health_score: :desc) }
  scope :recent, -> { order(created_at: :desc) }

  # JSON field accessors
  def social_links_list
    parse_json_field(read_attribute(:social_links))
  end

  def features_list
    parse_json_field(read_attribute(:features))
  end

  def prices_list
    parse_json_field(read_attribute(:prices))
  end

  def latest_audit_report
    audit_reports.order(created_at: :desc).first
  end

  def average_rating
    reviews.average(:rating) || 0
  end

  def reviews_count
    reviews.count
  end

  def photos_count
    raw_data&.dig('extracted', 'photos')&.count || 0
  end

  private

  def parse_json_field(value)
    return [] if value.nil? || value.empty?
    return value if value.is_a?(Array)
    return JSON.parse(value) if value.is_a?(String)
    []
  rescue JSON::ParserError
    []
  end
end
