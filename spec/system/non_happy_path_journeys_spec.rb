require 'rails_helper'

RSpec.describe 'Non-happy-path forecast journeys', type: :system do
  let(:address) { 'Times Square, New York' }
  let(:open_meteo_fixture) { Rails.root.join('spec/fixtures/open_meteo_response.json').read }
  let(:owm_fixture) { Rails.root.join('spec/fixtures/open_weather_map_response.json').read }

  before do
    Geocoder::Lookup::Test.add_stub(
      address,
      [{ 'postal_code' => '10036', 'latitude' => 40.758, 'longitude' => -73.985 }]
    )
  end

  context 'when Open-Meteo is down and the OpenWeatherMap key is present' do
    around do |example|
      previous = ENV.fetch('OWM_API_KEY', nil)
      ENV['OWM_API_KEY'] = 'test-key'
      example.run
    ensure
      ENV['OWM_API_KEY'] = previous
    end

    before do
      stub_request(:get, %r{api\.open-meteo\.com/v1/forecast}).to_return(status: 503, body: '')
      stub_request(:get, %r{api\.openweathermap\.org/data/2\.5/weather})
        .to_return(status: 200, body: owm_fixture, headers: { 'Content-Type' => 'application/json' })
    end

    specify 'the journey falls back to OpenWeatherMap and renders the forecast', :aggregate_failures do
      visit forecasts_path(address: address)
      expect(page).to have_content('18.3')
      expect(page).to have_content(I18n.t('forecasts.result.high'))
    end
  end

  context 'when both providers fail and there is no fallback key' do
    around do |example|
      previous = ENV.fetch('OWM_API_KEY', nil)
      ENV.delete('OWM_API_KEY')
      example.run
    ensure
      ENV['OWM_API_KEY'] = previous
    end

    before do
      stub_request(:get, %r{api\.open-meteo\.com/v1/forecast}).to_return(status: 503, body: '')
    end

    specify 'the journey shows the service unavailable error and hides the forecast', :aggregate_failures do
      visit forecasts_path(address: address)
      expect(page).to have_content(I18n.t('forecasts.errors.weather_service_unavailable'))
      expect(page).not_to have_content(I18n.t('forecasts.result.current_temperature'))
    end
  end

  context 'when the geocoder returns no results for the address' do
    let(:unknown_address) { 'gibberish text 12' }

    before { Geocoder::Lookup::Test.add_stub(unknown_address, []) }

    specify 'the journey shows the unresolvable address error and preserves the typed input', :aggregate_failures do
      visit root_path
      fill_in 'address', with: unknown_address
      click_button I18n.t('forecasts.form.submit')

      expect(page).to have_content(I18n.t('forecasts.errors.unresolvable_address'))
      expect(page).to have_field('address', with: unknown_address)
    end
  end
end
