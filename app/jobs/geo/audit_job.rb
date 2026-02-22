module Geo
  class AuditJob < ApplicationJob
    queue_as :default
    
    retry_on StandardError, wait: :polynomially_longer, attempts: 3

    def perform(location)
      # Create pending audit report
      audit_report = AuditReport.create!(
        user: location.user,
        location: location,
        overall_score: 0,
        status: :processing
      )

      begin
        # Perform analysis using new V2 service
        analyst_service = Ai::AnalystServiceV2.new
        analysis_result = analyst_service.analyze_location(location)

        # Update audit report with new format results
        audit_report.update!(
          overall_score: analysis_result[:overall_score],
          score_breakdown: analysis_result[:score_breakdown],
          summary: analysis_result[:summary],
          positives: analysis_result[:positives],
          negatives: analysis_result[:negatives],
          action_plan: analysis_result[:action_plan],
          analysis_summary: analysis_result[:summary], # For backward compatibility
          status: :completed,
          completed_at: Time.current
        )

        # Update location health score
        location.update!(health_score: analysis_result[:overall_score])

        # Broadcast update via Turbo Stream
        broadcast_update(audit_report)

        Rails.logger.info("Audit completed for Location #{location.id}: Score #{analysis_result[:overall_score]}")

      rescue StandardError => e
        audit_report.update!(
          status: :failed,
          analysis_summary: "Audit failed: #{e.message}"
        )
        
        Rails.logger.error("Audit failed for Location #{location.id}: #{e.message}")
        Rails.logger.error(e.backtrace.join("\n"))
        
        raise e # Re-raise for retry mechanism
      end
    end

    private

    def broadcast_update(audit_report)
      return unless defined?(Turbo::StreamsChannel)

      Turbo::StreamsChannel.broadcast_replace_to(
        "audit_reports_#{audit_report.user_id}",
        target: "audit_report_#{audit_report.id}",
        partial: "audit_reports/audit_report",
        locals: { audit_report: audit_report }
      )

      Turbo::StreamsChannel.broadcast_update_to(
        "location_#{audit_report.location_id}_score",
        target: "location_score_#{audit_report.location_id}",
        html: audit_report.overall_score.round
      )
    end
  end
end
