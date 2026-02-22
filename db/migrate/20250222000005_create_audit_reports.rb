class CreateAuditReports < ActiveRecord::Migration[7.2]
  def change
    create_table :audit_reports do |t|
      t.references :user, null: false, foreign_key: true
      t.references :location, null: false, foreign_key: true
      t.decimal :overall_score, precision: 5, scale: 2, null: false
      t.jsonb :score_breakdown, default: {}
      t.jsonb :recommendations, default: {}
      t.string :status, null: false, default: 'pending'
      t.text :analysis_summary
      t.jsonb :comparison_with_benchmark, default: {}
      t.datetime :completed_at

      t.timestamps
    end

    add_index :audit_reports, :location_id unless index_exists?(:audit_reports, :location_id)
    add_index :audit_reports, :status unless index_exists?(:audit_reports, :status)
    add_index :audit_reports, :overall_score unless index_exists?(:audit_reports, :overall_score)
    add_index :audit_reports, :created_at unless index_exists?(:audit_reports, :created_at)
  end
end
