require 'rails_helper'

RSpec.describe 'SPA happy path journey', type: :system do
  include_context 'with weather API stubs'

  before do
    stub_geocoder('Times Square, NY', latitude: 40.758, longitude: -73.985, postal_code: '10036')
    stub_geocoder('Brooklyn, NY', latitude: 40.6782, longitude: -73.9442, postal_code: '11201')
    stub_open_meteo_success(latitude: 40.758)
    stub_open_meteo_success(latitude: 40.6782)
    stub_open_meteo_success(latitude: -27.59)
    stub_geocoder('Florianópolis, SC', latitude: -27.59, longitude: -48.55, postal_code: nil)
    Geocoder::Lookup::Test.add_stub([-27.59, -48.55], [{ 'postal_code' => '88010-100' }])
  end

  specify 'address search reveals city, weather, extended forecast and applies condition background' do
    visit '/'
    perform_search(address: 'Times Square, NY')

    expect(page).to have_content('10036', wait: 5)
    expect(page).to have_content('18.3')
    expect(page).to have_content(I18n.t('forecasts.conditions.cloudy'))
    expect(page).to have_content(/#{I18n.t('forecasts.result.extended')}/i)
    expect(page.evaluate_script('document.body.classList.contains("bg-condition-cloudy")')).to be true
  end

  specify 'two sequential searches accumulate as recent pills tied to the same session' do
    visit '/'
    perform_search(address: 'Times Square, NY')
    expect(page).to have_content('10036', wait: 5)

    perform_search(address: 'Brooklyn, NY')
    expect(page).to have_content('11201', wait: 5)
    expect(page).to have_button(text: /Times Square/, wait: 2)
    expect(page).to have_button(text: /Brooklyn/, wait: 2)
  end

  specify 'switching to Zip Code mode and submitting a US zip resolves and renders forecast' do
    stub_geocoder('10036, USA', latitude: 40.758, longitude: -73.985, postal_code: '10036')

    visit '/'
    perform_search(address: '10036', mode: 'zip')

    expect(page).to have_content('10036', wait: 5)
    expect(page).to have_content('18.3')
  end

  specify 'mixing address then zip flows preserves recent pills across both modes' do
    stub_geocoder('10036, USA', latitude: 40.758, longitude: -73.985, postal_code: '10036')

    visit '/'
    perform_search(address: 'Times Square, NY')
    expect(page).to have_content('10036', wait: 5)

    perform_search(address: '10036', mode: 'zip')
    expect(page).to have_content('18.3', wait: 5)
    expect(page).to have_button(text: /Times Square/, wait: 2)
  end

  specify 'forward geocoder lacking postal_code falls back to reverse and still resolves' do
    visit '/'
    perform_search(address: 'Florianópolis, SC')

    expect(page).to have_content('88010100', wait: 5)
    expect(page).to have_content('18.3')
  end

  specify 'empty state renders form without enqueueing a job' do
    expect { visit '/' }.not_to have_enqueued_job(ForecastSearchJob)
    expect(page).to have_css('form[data-controller~="segmented-control"]')
    expect(page).not_to have_css('#forecast_weather_slot')
  end

  specify 'mobile portrait keeps submit button at >=44px touch target' do
    page.driver.resize(375, 667)
    visit '/'

    submit = find_button(I18n.t('forecasts.form.submit'))
    height = submit.evaluate_script('this.getBoundingClientRect().height')
    expect(height).to be >= 44
  end
end
