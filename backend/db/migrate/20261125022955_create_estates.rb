class CreateEstates < ActiveRecord::Migration[8.1]
  def change
    create_table :estates do |t|
      t.decimal :price, null: false, precision: 10, scale: 2
      t.text :description, null: false
      t.references :user, null: false, foreign_key: true

      t.timestamps
    end
  end
end
