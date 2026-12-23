class HealthController < ActionController::Base
  def show
    ActiveRecord::Base.connection.verify!
    head :ok
  rescue ActiveRecord::ActiveRecordError
    head :service_unavailable
  end
end
