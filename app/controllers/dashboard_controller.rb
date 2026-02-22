class DashboardController < ApplicationController
  def index
    @locations = current_user.locations.recent.limit(10)
    @audit_reports = current_user.audit_reports.recent.completed.limit(5)
    @stats = calculate_stats
  end

  private

  def calculate_stats
    locations = current_user.locations
    reports = current_user.audit_reports.completed

    {
      total_locations: locations.count,
      total_audits: reports.count,
      average_score: reports.average(:overall_score)&.round(2) || 0,
      locations_need_attention: locations.where('health_score < ?', 60).count,
      recent_audits: reports.where('created_at > ?', 7.days.ago).count
    }
  end
end
