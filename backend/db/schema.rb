# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_20_143350) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "btree_gist"
  enable_extension "pg_catalog.plpgsql"

  create_table "addresses", force: :cascade do |t|
    t.string "street", null: false
    t.string "city", null: false
    t.string "country", default: "MX", null: false
    t.string "postal_code", null: false
    t.bigint "estate_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["estate_id"], name: "index_addresses_on_estate_id", unique: true
  end

  create_table "contracts", force: :cascade do |t|
    t.string "occupier_name", null: false
    t.date "start_date", null: false
    t.date "finish_date", null: false
    t.string "payment_method", default: "cash", null: false
    t.bigint "estate_id", null: false
    t.integer "payment_day", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["estate_id"], name: "index_contracts_on_estate_id"
    t.check_constraint "finish_date > start_date", name: "contracts_finish_after_start"
    t.check_constraint "payment_day >= 1 AND payment_day <= 31", name: "contracts_payment_day_range"
    t.exclusion_constraint "estate_id WITH =, daterange(start_date, finish_date, '[]'::text) WITH &&", using: :gist, name: "contracts_no_overlap_per_estate"
  end

  create_table "estates", force: :cascade do |t|
    t.decimal "price", precision: 10, scale: 2, null: false
    t.text "description", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_estates_on_user_id"
  end

  create_table "receipts", force: :cascade do |t|
    t.bigint "contract_id", null: false
    t.date "expedition_date", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.string "amount_in_words", null: false
    t.text "notes", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["contract_id"], name: "index_receipts_on_contract_id"
    t.index ["expedition_date"], name: "index_receipts_on_expedition_date"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "password_digest", null: false
    t.string "email_address", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "addresses", "estates"
  add_foreign_key "contracts", "estates"
  add_foreign_key "estates", "users"
  add_foreign_key "receipts", "contracts"
  add_foreign_key "sessions", "users"
end
