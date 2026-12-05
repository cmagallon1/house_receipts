class CreateContracts < ActiveRecord::Migration[8.1]
  def change
    enable_extension "btree_gist"

    create_table :contracts do |t|
      t.string :occupier_name, null: false
      t.date :start_date, null: false
      t.date :finish_date, null: false
      t.string :payment_method, null: false, default: "cash"
      t.references :estate, null: false, foreign_key: true
      t.integer :payment_day, null: false

      t.timestamps

      # Day of each month the payment is due, shorter months use their last day
      t.check_constraint "payment_day BETWEEN 1 AND 31", name: "contracts_payment_day_range"

      # Verifies that a contract finishes after it starts
      t.check_constraint "finish_date > start_date", name: "contracts_finish_after_start"

      # Avoids contract overlaps for an estate on the same period of time
      t.exclusion_constraint("estate_id WITH=, daterange(start_date, finish_date, '[]') WITH &&", using: :gist, name: "contracts_no_overlap_per_estate")
    end
  end
end
