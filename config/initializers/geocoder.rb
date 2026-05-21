Geocoder.configure(
  lookup: :nominatim,
  timeout: 5,
  use_https: true,
  http_headers: { 'User-Agent' => 'forecaster/1.0 (Ruby on Rails take-home)' }
)
