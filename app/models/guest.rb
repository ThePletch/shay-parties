class Guest < ApplicationRecord
  CONFIRMATION_LINK_LIFETIME = 30.minutes
  CONFIRMATION_RESEND_INTERVAL = 1.minute

  has_many :attendances, as: :attendee, dependent: :destroy
  has_many :poll_responses, as: :respondent, dependent: :destroy
  has_many :comments, as: :creator, dependent: :destroy
  has_many :events, through: :attendances

  validates :name, presence: true
  validates :email, presence: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  before_create :generate_guid

  def guest?
    true
  end

  def email_confirmed?
    email_confirmed_at.present?
  end

  def confirmation_recently_sent?
    confirmation_sent_at.present? && confirmation_sent_at > CONFIRMATION_RESEND_INTERVAL.ago
  end

  def confirmation_token(attendance:, change: nil)
    self.class.confirmation_verifier.generate(
      {
        "guest_id" => id,
        "attendance_id" => attendance.id,
        "email" => email,
        "sent_at" => confirmation_sent_at.to_f,
        "change" => change,
      },
      expires_in: CONFIRMATION_LINK_LIFETIME,
    )
  end

  def self.find_by_confirmation_token(token)
    payload = confirmation_verifier.verified(token.to_s)
    return unless payload

    guest = find_by(id: payload["guest_id"], email: payload["email"])
    return unless guest&.confirmation_sent_at&.to_f == payload["sent_at"]

    attendance = guest.attendances.find_by(id: payload["attendance_id"])
    return unless attendance

    [guest, attendance, payload["change"]]
  end

  def self.confirmation_verifier
    Rails.application.message_verifier(:guest_email_confirmation)
  end

  private

  def generate_guid
    self.guid = SecureRandom.uuid
  end
end
