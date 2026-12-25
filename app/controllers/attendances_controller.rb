class AttendancesController < ApplicationController
  before_action :require_user_or_guest_auth, except: [:create]
  before_action :set_event, only: [:create]
  before_action :set_owned_attendance_and_event, only: [:update]
  before_action :set_attendance, only: [:destroy]
  before_action :require_own_attendance_or_event, only: [:destroy]

  # POST /attendances
  def create
    if user_signed_in?
      create_user_attendance
    else
      create_guest_attendance
    end
  end

  def destroy
    if @attendance.destroy
      redirect_to event_path(@attendance.event), {notice: t('attendance.destroyed')}
    else
      redirect_to event_path(@attendance.event), {alert: t('destroyed_failed')}
    end
  end


  def update
    if attendance_params[:rsvp_status] == "No RSVP"
      result = @attendance.destroy
    else
      result = update_attendance
    end

    if result
      if @attendance.persisted?
        GuestRsvpCookie.new(cookies).write(@event, @attendance) if @attendance.attendee.guest?
        redirect_to event_path(@event), notice: update_notice
      else
        GuestRsvpCookie.new(cookies).delete(@event) if @authenticated_user.guest?
        redirect_to event_path(@event), notice: t('attendance.destroyed')
      end
    else
      redirect_to event_path(@event), alert: @attendance.errors.full_messages.to_sentence.presence, status: :unprocessable_entity
    end
  end

  private

  def create_user_attendance
    claimed_attendance = Attendance.claim_guest_rsvp!(event: @event, user: current_user)
    @attendance = claimed_attendance || @event.attendances.build(
      attendee: current_user,
      rsvp_status: attendance_params[:rsvp_status],
    )

    if upsert(@attendance, @event)
      redirect_to event_path(@event), notice: t('attendance.created')
    else
      render_rsvp_failure
    end
  end

  def create_guest_attendance
    guest = Guest.new(attendance_params[:attendee_attributes])
    email = guest.email.to_s
    created = false

    @event.with_lock do
      if email.present? && GuestAttendanceLookup.user_rsvp(event: @event, email: email)
        store_location_for(:user, event_path(@event))
        redirect_to new_user_session_path, alert: t('attendance.rejection.account_rsvp')
        return
      end

      existing = email.present? && GuestAttendanceLookup.individual_rsvp(event: @event, email: email)
      plus_ones = email.present? && existing.nil? ? GuestAttendanceLookup.plus_ones(event: @event, email: email) : []

      if existing || plus_ones.any?
        return unless verify_guest_turnstile!

        request_guest_confirmation(existing || plus_ones.first, guest)
        return
      end

      return unless verify_guest_turnstile!

      @attendance = @event.attendances.build(
        attendee: guest,
        rsvp_status: attendance_params[:rsvp_status],
      )
      created = upsert(@attendance, @event)
    end

    if created
      GuestRsvpCookie.new(cookies).write(@event, @attendance)
      redirect_to event_path(@event), notice: t('attendance.created_as_guest', email: guest.email)
    else
      render_rsvp_failure
    end
  end

  def request_guest_confirmation(attendance, submitted_guest)
    change = {
      "rsvp_status" => attendance_params[:rsvp_status],
      "name" => submitted_guest.name,
    }
    send_guest_confirmation(attendance, change: change)
    redirect_to event_path(@event), notice: t('attendance.confirmation_sent', email: attendance.attendee.email)
  end

  def send_guest_confirmation(attendance, change:)
    guest = attendance.attendee
    return if guest.confirmation_recently_sent?

    guest.update!(confirmation_sent_at: Time.current)
    GuestMailer.confirm_rsvp(guest: guest, attendance: attendance, change: change).deliver_now
  end

  def update_attendance
    if @attendance.attendee.guest?
      new_email = attendance_params.dig(:attendee_attributes, :email)
      if new_email.present?
        normalized = Guest.normalize_value_for(:email, new_email)
        if normalized != @attendance.attendee.email
          if email_taken_on_event?(normalized)
            @attendance.errors.add(:base, :email_already_rsvped)
            return false
          end
          @attendance.attendee.email_confirmed_at = nil
          @attendance.attendee.confirmation_sent_at = nil
        end
      end
    end

    upsert(@attendance, @event)
  end

  def email_taken_on_event?(email)
    GuestAttendanceLookup.individual_rsvp(event: @event, email: email).present? ||
      GuestAttendanceLookup.user_rsvp(event: @event, email: email).present? ||
      GuestAttendanceLookup.plus_ones(event: @event, email: email).any? { |plus_one| plus_one.id != @attendance.id }
  end

  def update_notice
    if @attendance.attendee.guest?
      t('attendance.updated_as_guest', email: @attendance.attendee.email)
    else
      t('attendance.updated')
    end
  end

  def render_rsvp_failure
    render 'events/show', alert: t('activerecord.errors.models.attendance.rejection') + ": " + @attendance.errors.full_messages.join(". "), status: :unprocessable_entity
  end

  def verify_guest_turnstile!
    return true if Cloudflare::Turnstile.verify(params["cf-turnstile-response"], remote_ip: request.remote_ip)

    @attendance = @event.attendances.build(attendee: Guest.new(attendance_params[:attendee_attributes]), rsvp_status: attendance_params[:rsvp_status])
    @attendance.errors.add(:base, t("turnstile.failed"))
    flash.now[:alert] = t("turnstile.failed")
    render "events/show", status: :unprocessable_content
    false
  end

  def upsert(attendance, event)
    attendance.update(attendance_params_for_upsert(attendance, attendance_params, event))
  end

  def attendance_params_for_upsert(attendance, params, event)
    upsert_params = {
      **params,
      'event_id' => event.id,
      'plus_ones_attributes' => (attendance_params['plus_ones_attributes'] || {}).transform_values do |plus_one|
        {
          **plus_one,
          'attendee_type' => 'Guest',
          'event_id' => event.id,
          'rsvp_status' => params['rsvp_status'],
        }
      end,
    }
    upsert_params.except!('attendee_attributes', :attendee_attributes) unless attendance.attendee.guest?
    upsert_params
  end

  def require_user_or_guest_auth
    unless @authenticated_user
      redirect_to new_user_session_path, alert: t('attendance.rejection.unauthenticated')
      return
    end
  end

  def set_owned_attendance_and_event
    @attendance = @authenticated_user.attendances.includes(:event).preload(:attendee).find(params[:id])
    @event = @attendance.event
  end

  def set_attendance
    @attendance = Attendance.includes(:event).preload(:attendee).find(params[:id])
  end

  def require_own_attendance_or_event
    permissible_states = [
      # this is your attendance
      Proc.new{ @attendance.attendee == @authenticated_user },
      # this is your plus-one
      Proc.new{ @attendance.parent_attendance.try(:attendee) == @authenticated_user },
      # you own this event
      Proc.new{ @attendance.event.owned_by?(current_user) },
    ]

    if permissible_states.lazy.none?{|state| state.call }
      redirect_to event_path(@attendance.event), alert: t('attendance.rejection.unauthorized_removal')
    end
  end

  def set_event
    @event = Event.friendly.find_by_friendly_id(params[:event_id])
  end

  # Once an RSVP is created, you can't change its attendee or its event.
  def attendance_params
    params.require(:attendance).permit(
      :rsvp_status,
      attendee_attributes: [
        :id,
        :name,
        :email,
      ],
      plus_ones_attributes: [
        :_destroy,
        :id,
        :event_id,
        {attendee_attributes: [:id, :name, :email]},
      ])
  end
end
