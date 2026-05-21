require 'rails_helper'

RSpec.describe 'SPA partial error states', type: :system do
  specify 'geocoder finds nothing -> full card error replaces result frame', :aggregate_failures do
    Geocoder::Lookup::Test.add_stub('asdfgh', [])

    visit '/'
    fill_in('address', with: 'asdfgh')
    click_button I18n.t('forecasts.form.submit')

    expect(page).to have_css('#forecast_result', wait: 5)
    wait_for_cable_subscription
    perform_enqueued_jobs

    expect(page).to have_content(I18n.t('forecasts.errors.unresolvable_address'), wait: 5)
    expect(page).to have_content('asdfgh')
  end

  specify 'geocoder ok but weather providers all fail -> inline error in weather slot only', :aggregate_failures do
    Geocoder::Lookup::Test.add_stub(
      'Times Square, NY',
      [{ 'latitude' => 40.758, 'longitude' => -73.985, 'postal_code' => '10036' }]
    )
    stub_request(:get, /api\.open-meteo\.com/).to_return(status: 503)
    stub_request(:get, /api\.openweathermap\.org/).to_return(status: 503)

    visit '/'
    fill_in('address', with: 'Times Square, NY')
    click_button I18n.t('forecasts.form.submit')

    expect(page).to have_css('#forecast_weather_slot', wait: 5)
    wait_for_cable_subscription
    perform_enqueued_jobs

    expect(page).to have_content('10036', wait: 5)
    expect(page).to have_content(I18n.t('forecasts.errors.weather_service_unavailable'), wait: 5)
  end
end
