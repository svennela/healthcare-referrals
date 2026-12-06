class CreateReferrals < ActiveRecord::Migration[8.1]
  # Keep these lists aligned with Referral::SPECIALTIES and Referral.statuses.
  # The migration does not call the model, so the schema stays loadable on its own.
  SPECIALTIES = %w[
    cardiology
    dermatology
    neurology
    oncology
    orthopedics
    pediatrics
    psychiatry
    radiology
  ].freeze

  STATUSES = %w[pending processing completed failed].freeze

  def change
    create_table :referrals do |t|
      t.references :patient, null: false, foreign_key: { on_delete: :restrict }
      t.string :specialty, null: false
      t.string :status, null: false, default: "pending"
      t.text :notes

      t.timestamps
    end

    add_index :referrals, :status
    add_index :referrals, :created_at

    add_check_constraint :referrals, inclusion_sql("specialty", SPECIALTIES), name: "referrals_specialty_check"
    add_check_constraint :referrals, inclusion_sql("status", STATUSES), name: "referrals_status_check"
  end

  private

  def inclusion_sql(column, values)
    quoted = values.map { |value| connection.quote(value) }.join(", ")
    "#{column} IN (#{quoted})"
  end
end
