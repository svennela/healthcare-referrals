class Referral < ApplicationRecord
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

  belongs_to :patient, inverse_of: :referrals

  # String values keep the database check constraint and the API payload identical.
  enum :status, {
    pending: "pending",
    processing: "processing",
    completed: "completed",
    failed: "failed"
  }, default: :pending, validate: true

  before_validation :normalize_attributes

  validates :specialty, presence: true
  validates :specialty, inclusion: { in: SPECIALTIES }, allow_blank: true
  validates :notes, length: { maximum: 2_000 }, allow_nil: true

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  private

  def normalize_attributes
    self.specialty = specialty.to_s.strip.downcase.presence
    self.notes = notes.is_a?(String) ? notes.strip.presence : notes
  end
end
