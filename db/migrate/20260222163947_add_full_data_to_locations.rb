class AddFullDataToLocations < ActiveRecord::Migration[7.2]
  def change
    add_column :locations, :full_html, :text
    add_column :locations, :full_text, :text
  end
end
