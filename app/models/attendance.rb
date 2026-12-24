class Attendance < ApplicationRecord
  include CanBeAPlusOne
  include CanHavePlusOnes
  RSVP_TYPES = %w(Yes Maybe No)

  after_destroy :clean_up_guest_on_destroy
  after_destroy :clean_up_poll_responses

  belongs_to :event
  belongs_to :attendee, polymorphic: true
  belongs_to :user, -> { where(attendances: { attendee_type: "User" }) }, foreign_key: :attendee_id, optional: true
  belongs_to :guest, -> { where(attendances: { attendee_type: "Guest" }) }, foreign_key: :attendee_id, optional: true
  accepts_nested_attributes_for :attendee, allow_destroy: true

  scope :going, -> { where(rsvp_status: "Yes") }
  scope :maybe, -> { where(rsvp_status: "Maybe") }
  scope :not_going, -> { where(rsvp_status: "No") }

  validates :event, presence: true
  validates :attendee, presence: true
  validates :rsvp_status, inclusion: {in: RSVP_TYPES}
  validates :attendee_type, exclusion: {in: ["User"]}, if: -> { attendance_id.present? }

  def self.claim_guest_rsvp!(event:, user:)
    return unless user.confirmed?
    return if event.attendances.exists?(attendee: user)

    guest_attendances = event.attendances
                             .where(attendee_type: "Guest")
                             .includes(:attendee)
                             .select { |attendance| attendance.attendee.email == user.email }
    claimed = guest_attendances.reject(&:plus_one?).max_by(&:updated_at) || guest_attendances.max_by(&:updated_at)
    return unless claimed

    guest = claimed.attendee
    transaction do
      guest.lock!
      claimed.update!(attendee: user, parent_attendance: nil)
      event.comments.where(creator: guest).update_all(creator_type: "User", creator_id: user.id)
      event.comments.where(editor: guest).update_all(editor_type: "User", editor_id: user.id)
      PollResponse.where(respondent: guest, poll_option: PollOption.joins(:poll).where(polls: {event_id: event.id}))
                   .update_all(respondent_type: "User", respondent_id: user.id)
      guest.destroy! unless guest.attendances.exists?
    end
    claimed
  end

  def attending?
    %w(Yes Maybe).include?(rsvp_status)
  end

  def plus_one?
    attendance_id.present?
  end

  def build_attendee(params)
    self.attendee = attendee_type.constantize.new(params)
  end

  private

  def clean_up_guest_on_destroy
    self.attendee.destroy! if self.attendee.is_a?(Guest)
  end

  def clean_up_poll_responses
    self.attendee.poll_responses.joins(poll_option: :poll).where(polls: {event_id: self.event.id}).destroy_all
  end
end
