require 'capybara/cuprite'

Capybara.register_driver(:cuprite_in_container) do |app|
  Capybara::Cuprite::Driver.new(
    app,
    browser_path: ENV.fetch('CUPRITE_CHROME_PATH', '/usr/bin/chromium'),
    window_size: [1280, 800],
    browser_options: { 'no-sandbox': nil, 'disable-dev-shm-usage': nil },
    process_timeout: 20,
    timeout: 15,
    inspector: false,
    headless: true
  )
end

Capybara.javascript_driver = :cuprite_in_container
Capybara.default_driver = :cuprite_in_container
Capybara.server = :puma, { Silent: true }

RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by :cuprite_in_container
  end
end
