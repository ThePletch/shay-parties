class CollapseDuplicateEmailRsvps < ActiveRecord::Migration[7.2]
  def up
    Attendance.collapse_duplicate_email_rsvps!
  end

  def down
  end
end
