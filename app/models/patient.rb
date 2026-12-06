class Patient < ApplicationRecord
  NAME_FORMAT = /\A[\p{L}]+(?:[ '\-][\p{L}]+)*\z/
  EXTERNAL_ID_FORMAT = /\A[A-Z0-9](?:[A-Z0-9_-]*[A-Z0-9])?\z/
  OLDEST_DATE_OF_BIRTH = Date.new(1900, 1, 1)

  has_many :referrals, dependent: :restrict_with_exception, inverse_of: :patient

  before_validation :normalize_attributes

  validates :first_name, :last_name, presence: true, length: { maximum: 100 }
  validates :first_name, :last_name, format: { with: NAME_FORMAT }, allow_blank: true
  validates :external_id,
    presence: true,
    uniqueness: { case_sensitive: true },
    length: { minimum: 3, maximum: 64 },
    format: { with: EXTERNAL_ID_FORMAT }
  validates :date_of_birth, presence: true
  validate :date_of_birth_must_be_plausible

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  private

  def normalize_attributes
    self.first_name = first_name.to_s.strip
    self.last_name = last_name.to_s.strip
    self.external_id = external_id.to_s.strip.upcase
  end

  def date_of_birth_must_be_plausible
    return if date_of_birth.blank?

    if date_of_birth > Date.current
      errors.add(:date_of_birth, "cannot be in the future")
    elsif date_of_birth < OLDEST_DATE_OF_BIRTH
      errors.add(:date_of_birth, "must be on or after 1900-01-01")
    end
  end
end
