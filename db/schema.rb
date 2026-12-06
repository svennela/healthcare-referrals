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

ActiveRecord::Schema[8.1].define(version: 2026_12_05_120001) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "patients", force: :cascade do |t|
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.date "date_of_birth", null: false
    t.string "external_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_id"], name: "index_patients_on_external_id", unique: true
  end

  create_table "referrals", force: :cascade do |t|
    t.bigint "patient_id", null: false
    t.string "specialty", null: false
    t.string "status", default: "pending", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_referrals_on_created_at"
    t.index ["patient_id"], name: "index_referrals_on_patient_id"
    t.index ["status"], name: "index_referrals_on_status"
    t.check_constraint "specialty::text = ANY (ARRAY['cardiology'::character varying, 'dermatology'::character varying, 'neurology'::character varying, 'oncology'::character varying, 'orthopedics'::character varying, 'pediatrics'::character varying, 'psychiatry'::character varying, 'radiology'::character varying]::text[])", name: "referrals_specialty_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'processing'::character varying, 'completed'::character varying, 'failed'::character varying]::text[])", name: "referrals_status_check"
  end

  add_foreign_key "referrals", "patients", on_delete: :restrict
end
