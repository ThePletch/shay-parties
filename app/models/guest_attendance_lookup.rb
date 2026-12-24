class GuestAttendanceLookup
  def self.individual_rsvp(event:, email:)
    event.attendances
         .where(attendee_type: "Guest", attendance_id: nil)
         .includes(:attendee)
         .select { |attendance| attendance.attendee.email == email }
         .max_by(&:updated_at)
  end

  def self.plus_ones(event:, email:)
    event.attendances
         .where(attendee_type: "Guest")
         .where.not(attendance_id: nil)
         .includes(:attendee, parent_attendance: :attendee)
         .select { |attendance| attendance.attendee.email == email }
  end

  def self.user_rsvp(event:, email:)
    event.attendances
         .where(attendee_type: "User")
         .includes(:attendee)
         .find { |attendance| attendance.attendee.email.downcase == email }
  end
end
