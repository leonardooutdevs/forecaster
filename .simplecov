SimpleCov.start 'rails' do
  enable_coverage :branch

  add_filter do |source_file|
    next true if source_file.filename.include?('/bin/')
    next true if source_file.filename.include?('/config/')
    next true if source_file.filename.include?('/db/')
    next true if source_file.filename.include?('/lib/tasks/')
    next true if source_file.filename.include?('/spec/')
    next true if source_file.filename.include?('/app/channels/')
    next true if source_file.filename.include?('/app/jobs/')
    next true if source_file.filename.include?('/app/mailers/')
    next true if source_file.filename.include?('/app/models/')
    next true if source_file.filename.include?('/app/helpers/')
    next true if source_file.filename.include?('/app/javascript/')
    next true if source_file.filename.include?('/app/views/')
    next true if source_file.filename.end_with?('/application_controller.rb')
    next true if source_file.filename.end_with?('/application_record.rb')
    next true if source_file.filename.end_with?('/application_mailer.rb')
    next true if source_file.filename.end_with?('/application_job.rb')
    next true if source_file.filename.end_with?('/application_helper.rb')

    false
  end

  add_group 'Services', 'app/services'
  add_group 'Values', 'app/values'
  add_group 'Controllers', 'app/controllers'
  add_group 'Views', 'app/views'

  minimum_coverage line: 100, branch: 100
end
