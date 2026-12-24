# frozen_string_literal: true

module Webhooks
  class SesController < ApplicationController
    skip_forgery_protection
    skip_before_action :store_user_location!

    def create
      body = request.raw_post
      unless Sns::Verifier.authentic?(body)
        head :forbidden
        return
      end

      payload = JSON.parse(body)
      unless allowed_topic?(payload["TopicArn"])
        head :forbidden
        return
      end

      case payload["Type"]
      when "SubscriptionConfirmation", "UnsubscribeConfirmation"
        confirm_subscription(payload["SubscribeURL"])
      when "Notification"
        Ses::NotificationProcessor.process(payload["Message"])
      end

      head :ok
    rescue Sns::Https::FetchError
      head :service_unavailable
    rescue JSON::ParserError
      head :bad_request
    end

    private

    def allowed_topic?(topic_arn)
      expected = ENV["SES_EVENTS_TOPIC_ARN"].presence
      expected.nil? || topic_arn == expected
    end

    def confirm_subscription(url)
      return if url.blank?
      return unless url.start_with?("https://sns.", "https://sns-")

      uri = URI.parse(url)
      return unless uri.host&.end_with?(".amazonaws.com")

      response = Sns::Https.get(uri)
      return if response.is_a?(Net::HTTPSuccess)

      raise Sns::Https::FetchError, "subscription confirmation returned #{response.code}"
    end
  end
end
