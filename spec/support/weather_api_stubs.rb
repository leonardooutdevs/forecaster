RSpec.shared_context 'with weather API stubs' do
  let(:open_meteo_fixture) { Rails.root.join('spec/fixtures/open_meteo_response.json').read }

  def stub_geocoder(query, latitude:, longitude:, postal_code:)
    Geocoder::Lookup::Test.add_stub(
      query, [{ 'latitude' => latitude, 'longitude' => longitude, 'postal_code' => postal_code }]
    )
  end

  def stub_geocoder_empty(query)
    Geocoder::Lookup::Test.add_stub(query, [])
  end

  def stub_open_meteo_success(latitude:, body: open_meteo_fixture)
    stub_request(:get, 'https://api.open-meteo.com/v1/forecast')
      .with(query: hash_including('latitude' => latitude.to_s))
      .to_return(status: 200, body: body, headers: { 'Content-Type' => 'application/json' })
  end

  def stub_open_meteo_failure(status: 503)
    stub_request(:get, /api\.open-meteo\.com/).to_return(status: status)
  end
end
