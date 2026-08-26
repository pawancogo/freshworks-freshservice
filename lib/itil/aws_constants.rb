module Itil::AwsConstants
		
REGIONS = [
[1,"us-east-1","US East (N. Virginia)"],
[2,"us-west-1","US West (N. California)"],
[3,"us-west-2","US West (Oregon)"],
[4,"eu-west-1","EU (Ireland)"],
[5,"eu-central-1","EU (Frankfurt)"],
[6,"ap-southeast-1","Asia Pacific (Singapore)"],
[7,"ap-southeast-2","Asia Pacific (Sydney)"],
[8,"ap-northeast-1","Asia Pacific (Tokyo)"],
[9,"sa-east-1","South America (Sao Paulo)"],
[10,"ap-northeast-2","Asia Pacific (Seoul)"],
[11,"us-east-2","US East (Ohio)"],
[12,"ap-northeast-3","Asia Pacific (Osaka-Local)"],
[13,"ap-south-1","Asia Pacific (Mumbai)"],
[14,"ca-central-1","Canada (Central)"],
[15,"cn-north-1","China (Beijing)"],
[16,"cn-northwest-1","China (Ningxia)"],
[17,"eu-west-2","EU (London)"],
[18,"eu-west-3","EU (Paris)"],
[19,"us-gov-west-1","AWS GovCloud (US)"],
[20,"us-gov-east-1","AWS GovCloud (US-East)"],
[21, "eu-north-1", "EU (Stockholm)"],
[22, "af-south-1", "Africa (Cape Town)"],
[23, "ap-east-1", "Asia Pacific (Hong Kong)"],
[24, "eu-south-1", "Europe (Milan)"],
[25, "me-south-1", "Middle East (Bahrain)"]
]

REGION_NAMES_BY_ID = Hash[REGIONS.map { |i| [i[0], i[2]] }]
end
