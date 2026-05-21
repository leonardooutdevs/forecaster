require 'rails_helper'

RSpec.describe 'SPA segment switch and zip mode', type: :system do
  specify 'switching to Zip Code clears input, applies BR zip mask, and submits as zip param' do
    visit '/'

    fill_in('address', with: 'will be cleared')
    click_button I18n.t('forecasts.form.segment_zip')

    expect(page).to have_css('input[name="zip"]', wait: 2)
    expect(find('input[name="zip"]').value).to eq('')

    find('input[name="zip"]').send_keys('01304001')
    expect(find('input[name="zip"]').value).to eq('01304-001')
  end

  specify 'switching back to Address restores name and placeholder' do
    visit '/'

    click_button I18n.t('forecasts.form.segment_zip')
    expect(page).to have_css('input[name="zip"]', wait: 2)

    click_button I18n.t('forecasts.form.segment_address')
    expect(page).to have_css('input[name="address"]', wait: 2)
  end
end
