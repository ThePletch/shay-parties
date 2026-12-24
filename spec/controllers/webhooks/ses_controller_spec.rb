# frozen_string_literal: true

require "rails_helper"

RSpec.describe Webhooks::SesController, type: :controller do
  let(:payload) do
    {
      "Type" => "Notification",
      "Message" => { "eventType" => "Delivery" }.to_json,
    }.to_json
  end

  around do |example|
    original = ENV.delete("SES_EVENTS_TOPIC_ARN")
    example.run
  ensure
    if original
      ENV["SES_EVENTS_TOPIC_ARN"] = original
    else
      ENV.delete("SES_EVENTS_TOPIC_ARN")
    end
  end

  it "returns service unavailable when the signing certificate cannot be fetched" do
    allow(Sns::Verifier).to receive(:authentic?).and_raise(Sns::Https::FetchError, "execution expired")

    post :create, body: payload

    expect(response).to have_http_status(:service_unavailable)
  end

  it "rejects invalid SNS signatures" do
    allow(Sns::Verifier).to receive(:authentic?).and_return(false)

    post :create, body: payload

    expect(response).to have_http_status(:forbidden)
  end

  it "accepts a signed notification" do
    allow(Sns::Verifier).to receive(:authentic?).and_return(true)
    allow(Ses::NotificationProcessor).to receive(:process)

    post :create, body: payload

    expect(response).to have_http_status(:ok)
    expect(Ses::NotificationProcessor).to have_received(:process)
  end

  context "when SES_EVENTS_TOPIC_ARN is set" do
    let(:topic_arn) { "arn:aws:sns:us-east-1:123456789012:parties-ses-events" }
    let(:payload) do
      {
        "Type" => "Notification",
        "TopicArn" => topic_arn,
        "Message" => { "eventType" => "Delivery" }.to_json,
      }.to_json
    end

    around do |example|
      original = ENV["SES_EVENTS_TOPIC_ARN"]
      ENV["SES_EVENTS_TOPIC_ARN"] = topic_arn
      example.run
    ensure
      ENV["SES_EVENTS_TOPIC_ARN"] = original
    end

    it "accepts a notification from that topic" do
      allow(Sns::Verifier).to receive(:authentic?).and_return(true)
      allow(Ses::NotificationProcessor).to receive(:process)

      post :create, body: payload

      expect(response).to have_http_status(:ok)
      expect(Ses::NotificationProcessor).to have_received(:process)
    end

    it "rejects a signed notification from another topic" do
      allow(Sns::Verifier).to receive(:authentic?).and_return(true)
      allow(Ses::NotificationProcessor).to receive(:process)

      post :create, body: {
        "Type" => "Notification",
        "TopicArn" => "arn:aws:sns:us-east-1:999999999999:attacker",
        "Message" => { "eventType" => "Complaint" }.to_json,
      }.to_json

      expect(response).to have_http_status(:forbidden)
      expect(Ses::NotificationProcessor).not_to have_received(:process)
    end

    it "rejects a subscription confirmation from another topic" do
      allow(Sns::Verifier).to receive(:authentic?).and_return(true)
      allow(Sns::Https).to receive(:get)

      post :create, body: {
        "Type" => "SubscriptionConfirmation",
        "TopicArn" => "arn:aws:sns:us-east-1:999999999999:attacker",
        "SubscribeURL" => "https://sns.us-east-1.amazonaws.com/?Action=ConfirmSubscription",
      }.to_json

      expect(response).to have_http_status(:forbidden)
      expect(Sns::Https).not_to have_received(:get)
    end
  end

  it "accepts a signed notification from another topic when SES_EVENTS_TOPIC_ARN is unset" do
    allow(Sns::Verifier).to receive(:authentic?).and_return(true)
    allow(Ses::NotificationProcessor).to receive(:process)

    post :create, body: {
      "Type" => "Notification",
      "TopicArn" => "arn:aws:sns:us-east-1:999999999999:attacker",
      "Message" => { "eventType" => "Delivery" }.to_json,
    }.to_json

    expect(response).to have_http_status(:ok)
    expect(Ses::NotificationProcessor).to have_received(:process)
  end
end
