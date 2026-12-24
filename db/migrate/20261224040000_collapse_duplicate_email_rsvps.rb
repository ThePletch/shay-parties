class CollapseDuplicateEmailRsvps < ActiveRecord::Migration[7.2]
  def up
    Attendance.transaction do
      duplicate_email_rsvp_groups.each do |attendances|
        kept = attendances.min_by { |attendance| duplicate_email_rsvp_rank(attendance) }
        (attendances - [kept]).each { |discarded| absorb_duplicate_email_rsvp!(kept, discarded) }
      end
    end
  end

  def down
  end

  private

  def duplicate_email_rsvp_groups
    Attendance.includes(:attendee).group_by { |attendance|
      [attendance.event_id, attendance.attendee.email.to_s.strip.downcase]
    }.values.select { |attendances| attendances.size > 1 }
  end

  def duplicate_email_rsvp_rank(attendance)
    [
      attendance.attendee_type == "User" ? 0 : 1,
      attendance.plus_one? ? 1 : 0,
      attendance.created_at,
      attendance.id,
    ]
  end

  def absorb_duplicate_email_rsvp!(kept, discarded)
    move_rsvp_activity!(discarded, kept)
    Attendance.where(attendance_id: discarded.id).find_each do |plus_one|
      plus_one.update!(parent_attendance: kept.plus_one? ? nil : kept)
    end
    discarded.association(:plus_ones).reset
    discarded.destroy!
  end

  def move_rsvp_activity!(from_attendance, to_attendance)
    from_attendee = from_attendance.attendee
    to_attendee = to_attendance.attendee
    event = from_attendance.event
    event.comments.where(creator: from_attendee).update_all(creator_type: to_attendee.class.name, creator_id: to_attendee.id)
    event.comments.where(editor: from_attendee).update_all(editor_type: to_attendee.class.name, editor_id: to_attendee.id)

    kept_poll_ids = PollResponse.where(respondent: to_attendee, poll_option: PollOption.joins(:poll).where(polls: {event_id: event.id}))
                                .joins(poll_option: :poll)
                                .pluck("polls.id")
    PollResponse.where(respondent: from_attendee, poll_option: PollOption.joins(:poll).where(polls: {event_id: event.id}))
                .includes(poll_option: :poll)
                .each do |response|
      if kept_poll_ids.include?(response.poll.id)
        response.destroy!
      else
        response.update!(respondent: to_attendee)
      end
    end
  end
end
