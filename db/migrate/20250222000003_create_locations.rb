class CreateLocations < ActiveRecord::Migration[7.2]
  def change
    create_table :locations do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :address, null: false
      t.decimal :average_rating, precision: 3, scale: 2, default: 0
      t.string :category
      t.jsonb :raw_data, default: {}
      t.decimal :health_score, precision: 5, scale: 2, default: 0
      t.string :map_provider # yandex, google, etc.
      t.string :external_id # ID from map provider

      t.timestamps
    end

    add_index :locations, :health_score unless index_exists?(:locations, :health_score)
    add_index :locations, :external_id unless index_exists?(:locations, :external_id)
    add_index :locations, :raw_data, using: :gin unless index_exists?(:locations, :raw_data)
  end
end
