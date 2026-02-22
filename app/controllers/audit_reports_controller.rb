class AuditReportsController < ApplicationController
  before_action :set_audit_report, only: [:show, :destroy, :pdf]

  def index
    @audit_reports = current_user.audit_reports.recent
  end

  def show
    @location = @audit_report.location
    @score_breakdown = @audit_report.score_breakdown || {}
    @recommendations = @audit_report.recommendations || {}
    @comparison = @audit_report.comparison_with_benchmark || {}
    
    # Use new V2 template if summary field is present (new format)
    if @audit_report.summary.present?
      render 'audit_reports/report_v2'
    end
  end

  def create
    @location = current_user.locations.find(params[:location_id])
    
    # Trigger new audit
    Geo::AuditJob.perform_later(@location)
    
    redirect_to location_path(@location), notice: 'Audit started. You will be notified when it completes.'
  end

  def destroy
    @audit_report.destroy
    redirect_to audit_reports_url, notice: 'Audit report was successfully deleted.'
  end

  def pdf
    # Generate PDF version of the report
    respond_to do |format|
      format.html { render layout: 'pdf' }
      format.pdf do
        render pdf: "audit_report_#{@audit_report.id}",
               template: 'audit_reports/show',
               layout: 'pdf',
               page_size: 'A4'
      end
    end
  end

  private

  def set_audit_report
    @audit_report = current_user.audit_reports.find(params[:id])
  end
end
