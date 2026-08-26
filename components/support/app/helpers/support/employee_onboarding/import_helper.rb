module Support::EmployeeOnboarding::ImportHelper

  DATE_FORMAT = [
      [1, '%Y-%m-%d', "YYYY-MM-DD"],
      [2, '%m-%d-%Y', "MM-DD-YYYY"],
      [3, '%d-%m-%Y', "DD-MM-YYYY"]
  ]

  DATE_FORMAT_FOR_UI = Hash[*DATE_FORMAT.map { |i| [ i[2],i[0] ] }.flatten]
  DATE_FORMAT_FOR_RESQUE = Hash[*DATE_FORMAT.map { |i| [ i[0],i[1] ] }.flatten]

  MAX_FAILED_DISPLAY_COUNT = 100;      # setting to a big value until further confirmation

end