require 'rails_helper'

RSpec.describe 'Happy path forecast journey', type: :system do
  let(:address) { 'Times Square, New York' }
  let(:open_meteo_fixture) { Rails.root.join('spec/fixtures/open_meteo_response.json').read }

  before do
    Geocoder::Lookup::Test.add_stub(
      address,
      [{ 'postal_code' => '10036', 'latitude' => 40.758, 'longitude' => -73.985 }]
    )
    stub_request(:get, %r{api\.open-meteo\.com/v1/forecast})
      .to_return(status: 200, body: open_meteo_fixture, headers: { 'Content-Type' => 'application/json' })
  end

  specify 'a fresh search renders the forecast, and a repeat search shows the cache badge', :aggregate_failures do
    visit root_path
    expect(page).to have_content(I18n.t('forecasts.title'))
    expect(page).not_to have_content(I18n.t('forecasts.result.current_temperature'))

    fill_in 'address', with: address
    click_button I18n.t('forecasts.form.submit')

    expect(page).to have_content('18.3')
    expect(page).to have_content(I18n.t('forecasts.result.high'))
    expect(page).to have_content('22.5')
    expect(page).to have_content(I18n.t('forecasts.result.low'))
    expect(page).to have_content('14.2')
    expect(page).to have_content(I18n.t('forecasts.result.extended'))
    expect(page).not_to have_content(I18n.t('forecasts.result.cache_indicator'))

    fill_in 'address', with: address
    click_button I18n.t('forecasts.form.submit')

    expect(page).to have_content('18.3')
    expect(page).to have_content(I18n.t('forecasts.result.cache_indicator'))
  end
end
