class AddNewFormatToAuditReports < ActiveRecord::Migration[7.2]
  def change
    add_column :audit_reports, :summary, :text
    add_column :audit_reports, :positives, :text
    add_column :audit_reports, :negatives, :text
    add_column :audit_reports, :action_plan, :text
  end
end
