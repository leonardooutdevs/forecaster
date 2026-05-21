module CableSubscriptionHelper
  def wait_for_cable_subscription(timeout: 5)
    Timeout.timeout(timeout) do
      sleep 0.05 until page.has_css?('turbo-cable-stream-source[connected]', visible: :all, wait: 0)
    end
  end

  def perform_search(address:, mode: 'address')
    _fill_search_field(address, mode)
    click_button I18n.t('forecasts.form.submit')
    expect(page).to have_css('#forecast_weather_slot', wait: 5)
    wait_for_cable_subscription
    perform_enqueued_jobs
  end

  private

  def _fill_search_field(address, mode)
    click_button(I18n.t("forecasts.form.segment_#{mode}")) if mode == 'zip'
    fill_in(mode == 'zip' ? 'zip' : 'address', with: address)
  end
end

RSpec.configure do |config|
  config.include CableSubscriptionHelper, type: :system
end
