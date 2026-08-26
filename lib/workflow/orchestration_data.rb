# frozen_string_literal: true

module Workflow::OrchestrationData
  include Marketplace::ApiActions
  SERVICE_CATEGORY = {
              okta: 'HR Management',
              azure: 'HR Management',
              awslamda: 'DevOps',
              zoom: 'Application Access',
              microsoftad: 'HR Management',
              aws: 'Cloud',
              azure_cloud: 'Cloud',
              aws_discovery: 'Cloud'
            }.freeze

  D42_APP_REQUIRING_CALLBACK = ['device42_for_freshservice'].freeze
  CLOUD_APPS_REQUIRING_CALLBACK = %w(kubernetes_cloud_discovery aws_cloud_discovery vmware_vcenter_cloud_discovery google_cloud_discovery_3 azure_cloud_discovery).freeze
  ORCH_APPS_REQUIRING_CALLBACK = ['salesforce_-_orch'].freeze
  ORCH_APPS_MAP = { 'okta_-_orch' => :okta, 'aws_ec2_-_orch' => :aws, 'azure_ad_-_orch' => :azure, 'slack_-_orch' => :slack , 'aws_lambda_-_orch' => :awslamda , 'google_calendar_-_orch' => :gcalendar , 'microsoft_active_directory_-_orch' => :microsoftad, 'zoom_-_orch' => :zoom, 'ms_teams_-_orch' => :msteams, 'azure_cloud_-_orch' => :azure_cloud }
  CLOUD_APPS_MAP = { 'aws_cloud_discovery' => :aws_discovery }
  AWS_INSTANCE_TYPES = {
    'mac1': ['mac1.metal'], 't4g': ['t4g.nano', 't4g.micro', 't4g.small', 't4g.medium', 't4g.large', 't4g.xlarge', 't4g.2xlarge'], 't3': ['t3.nano', 't3.micro', 't3.small', 't3.medium', 't3.large', 't3.xlarge', 't3.2xlarge'],
    't2': ['t2.nano', 't2.micro', 't2.small', 't2.medium', 't2.large', 't2.xlarge', 't2.2xlarge'], 'm6g': ['m6g.medium', 'm6g.large', 'm6g.xlarge', 'm6g.2xlarge', 'm6g.4xlarge', 'm6g.8xlarge', 'm6g.12xlarge', 'm6g.16xlarge', 'm6g.metal', 'm6gd.medium', 'm6gd.large', 'm6gd.xlarge', 'm6gd.2xlarge', 'm6gd.4xlarge', 'm6gd.8xlarge', 'm6gd.12xlarge', 'm6gd.16xlarge', 'm6gd.metal'],
    'm6i': ['m6i.large', 'm6i.xlarge', 'm6i.2xlarge', 'm6i.4xlarge', 'm6i.8xlarge', 'm6i.12xlarge', 'm6i.16xlarge', 'm6i.24xlarge', 'm6i.32xlarge', 'm6i.metal'], 'm6a': ['m6a.large', 'm6a.xlarge', 'm6a.2xlarge', 'm6a.4xlarge', 'm6a.8xlarge', 'm6a.12xlarge', 'm6a.16xlarge', 'm6a.24xlarge', 'm6a.32xlarge', 'm6a.48xlarge'],
    'm5': ['m5.large', 'm5.xlarge', 'm5.2xlarge', 'm5.4xlarge', 'm5.8xlarge', 'm5.12xlarge', 'm5.16xlarge', 'm5.24xlarge', 'm5.metal', 'm5d.large', 'm5d.xlarge', 'm5d.2xlarge', 'm5d.4xlarge', 'm5d.8xlarge', 'm5d.12xlarge', 'm5d.16xlarge', 'm5d.24xlarge', 'm5d.metal'], 'm5a': ['m5a.large', 'm5a.xlarge', 'm5a.2xlarge', 'm5a.4xlarge', 'm5a.8xlarge', 'm5a.12xlarge', 'm5a.16xlarge', 'm5a.24xlarge', 'm5ad.large', 'm5ad.xlarge', 'm5ad.2xlarge', 'm5ad.4xlarge', 'm5ad.8xlarge', 'm5ad.12xlarge', 'm5ad.16xlarge', 'm5ad.24xlarge'],
    'm5n': ['m5n.large', 'm5n.xlarge', 'm5n.2xlarge', 'm5n.4xlarge', 'm5n.8xlarge', 'm5n.12xlarge', 'm5n.16xlarge', 'm5n.24xlarge', 'm5n.metal', 'm5dn.large', 'm5dn.xlarge', 'm5dn.2xlarge', 'm5dn.4xlarge', 'm5dn.8xlarge', 'm5dn.12xlarge', 'm5dn.16xlarge', 'm5dn.24xlarge', 'm5dn.metal'], 'm5zn': ['m5zn.large', 'm5zn.xlarge', 'm5zn.2xlarge', 'm5zn.3xlarge', 'm5zn.6xlarge', 'm5zn.12xlarge', 'm5zn.metal'],
    'm4': ['m4.large', 'm4.xlarge', 'm4.2xlarge', 'm4.4xlarge', 'm4.10xlarge', 'm4.16xlarge'], 'a1': ['a1.medium', 'a1.large', 'a1.xlarge', 'a1.2xlarge', 'a1.4xlarge', 'a1.metal'], 'c6g': ['c6g.medium', 'c6g.large', 'c6g.xlarge', 'c6g.2xlarge', 'c6g.4xlarge', 'c6g.8xlarge', 'c6g.12xlarge', 'c6g.16xlarge', 'c6g.metal', 'c6gd.medium', 'c6gd.large', 'c6gd.xlarge', 'c6gd.2xlarge', 'c6gd.4xlarge', 'c6gd.8xlarge', 'c6gd.12xlarge', 'c6gd.16xlarge', 'c6gd.metal'],
    'c6gn': ['c6gn.medium', 'c6gn.large', 'c6gn.xlarge', 'c6gn.2xlarge', 'c6gn.4xlarge', 'c6gn.8xlarge', 'c6gn.12xlarge', 'c6gn.16xlarge'], 'c6i': ['c6i.large', 'c6i.xlarge', 'c6i.2xlarge', 'c6i.4xlarge', 'c6i.8xlarge', 'c6i.12xlarge', 'c6i.16xlarge', 'c6i.24xlarge', 'c6i.32xlarge', 'c6i.metal'], 'Hpc6a': ['Hpc6a.48xlarge'], 'c5': ['c5.large', 'c5.xlarge', 'c5.2xlarge', 'c5.4xlarge', 'c5.9xlarge', 'c5.12xlarge', 'c5.18xlarge', 'c5.24xlarge', 'c5.metal', 'c5d.large', 'c5d.xlarge', 'c5d.2xlarge', 'c5d.4xlarge', 'c5d.9xlarge', 'c5d.12xlarge', 'c5d.18xlarge', 'c5d.24xlarge', 'c5d.metal'],
    'c5a': ['c5a.large', 'c5a.xlarge', 'c5a.2xlarge', 'c5a.4xlarge', 'c5a.8xlarge', 'c5a.12xlarge', 'c5a.16xlarge', 'c5a.24xlarge', 'c5ad.large', 'c5ad.xlarge', 'c5ad.2xlarge', 'c5ad.4xlarge', 'c5ad.8xlarge', 'c5ad.12xlarge', 'c5ad.16xlarge', 'c5ad.24xlarge'], 'c5n': ['c5n.large', 'c5n.xlarge', 'c5n.2xlarge', 'c5n.4xlarge', 'c5n.9xlarge', 'c5n.18xlarge', 'c5n.metal'], 'c4': ['c4.large', 'c4.xlarge', 'c4.2xlarge', 'c4.4xlarge', 'c4.8xlarge'],
    'r6g': ['r6g.medium', 'r6g.large', 'r6g.xlarge', 'r6g.2xlarge', 'r6g.4xlarge', 'r6g.8xlarge', 'r6g.12xlarge', 'r6g.16xlarge', 'r6g.metal', 'r6gd.medium', 'r6gd.large', 'r6gd.xlarge', 'r6gd.2xlarge', 'r6gd.4xlarge', 'r6gd.8xlarge', 'r6gd.12xlarge', 'r6gd.16xlarge', 'r6gd.metal'], 'r6i': ['r6i.large', 'r6i.xlarge', 'r6i.2xlarge', 'r6i.4xlarge', 'r6i.8xlarge', 'r6i.12xlarge', 'r6i.16xlarge', 'r6i.24xlarge', 'r6i.32xlarge', 'r6i.metal'],
    'r5': ['r5.large', 'r5.xlarge', 'r5.2xlarge', 'r5.4xlarge', 'r5.8xlarge', 'r5.12xlarge', 'r5.16xlarge', 'r5.24xlarge', 'r5.metal', 'r5d.large', 'r5d.xlarge', 'r5d.2xlarge', 'r5d.4xlarge', 'r5d.8xlarge', 'r5d.12xlarge', 'r5d.16xlarge', 'r5d.24xlarge', 'r5d.metal'], 'r5a': ['r5a.large', 'r5a.xlarge', 'r5a.2xlarge', 'r5a.4xlarge', 'r5a.8xlarge', 'r5a.12xlarge', 'r5a.16xlarge', 'r5a.24xlarge', 'r5ad.large', 'r5ad.xlarge', 'r5ad.2xlarge', 'r5ad.4xlarge', 'r5ad.8xlarge', 'r5ad.12xlarge', 'r5ad.16xlarge', 'r5ad.24xlarge'],
    'r5b': ['r5b.large', 'r5b.xlarge', 'r5b.2xlarge', 'r5b.4xlarge', 'r5b.8xlarge', 'r5b.12xlarge', 'r5b.16xlarge', 'r5b.24xlarge', 'r5b.metal'], 'r5n': ['r5n.large', 'r5n.xlarge', 'r5n.2xlarge', 'r5n.4xlarge', 'r5n.8xlarge', 'r5n.12xlarge', 'r5n.16xlarge', 'r5n.24xlarge', 'r5n.metal', 'r5dn.large', 'r5dn.xlarge', 'r5dn.2xlarge', 'r5dn.4xlarge', 'r5dn.8xlarge', 'r5dn.12xlarge', 'r5dn.16xlarge', 'r5dn.24xlarge', 'r5dn.metal'], 'r4': ['r4.large', 'r4.xlarge', 'r4.2xlarge', 'r4.4xlarge', 'r4.8xlarge', 'r4.16xlarge'],
    'x2gd': ['x2gd.medium', 'x2gd.large', 'x2gd.xlarge', 'x2gd.2xlarge', 'x2gd.4xlarge', 'x2gd.8xlarge', 'x2gd.12xlarge', 'x2gd.16xlarge', 'x2gd.metal'], 'x2idn': ['x2idn.16xlarge', 'x2idn.24xlarge', 'x2idn.32xlarge', 'x2idn.metal'], 'x2iedn': ['x2iedn.xlarge', 'x2iedn.2xlarge', 'x2iedn.4xlarge', 'x2iedn.8xlarge', 'x2iedn.16xlarge', 'x2iedn.24xlarge', 'x2iedn.32xlarge', 'x2iedn.metal'], 'x2iezn': ['x2iezn.2xlarge', 'x2iezn.4xlarge', 'x2iezn.6xlarge', 'x2iezn.8xlarge', 'x2iezn.12xlarge', 'x2iezn.metal'],
    'x1e': ['x1e.xlarge', 'x1e.2xlarge', 'x1e.4xlarge', 'x1e.8xlarge', 'x1e.16xlarge', 'x1e.32xlarge'], 'x1': ['x1.16xlarge', 'x1.32xlarge'], 'high_memory': ['u-6tb1.56xlarge', 'u-6tb1.112xlarge', 'u-6tb1.metal', 'u-9tb1.112xlarge', 'u-9tb1.metal', 'u-12tb1.112xlarge', 'u-12tb1.metal', 'u-18tb1.metal', 'u-24tb1.metal'], 'z1d': ['z1d.large', 'z1d.xlarge', 'z1d.2xlarge', 'z1d.3xlarge', 'z1d.6xlarge', 'z1d.12xlarge', 'z1d.metal'],
    'p4d': ['p4d.24xlarge'], 'p3': ['p3.2xlarge', 'p3.8xlarge', 'p3.16xlarge', 'p3dn.24xlarge'], 'p2': ['p2.xlarge', 'p2.8xlarge', 'p2.16xlarge'], 'dl1': ['dl1.24xlarge'], 'inf1': ['inf1.xlarge', 'inf1.2xlarge', 'inf1.6xlarge', 'inf1.24xlarge'], 'g5': ['g5.xlarge', 'g5.2xlarge', 'g5.4xlarge', 'g5.8xlarge', 'g5.16xlarge', 'g5.12xlarge', 'g5.24xlarge', 'g5.48xlarge'], 'g5g': ['g5g.xlarge', 'g5g.2xlarge', 'g5g.4xlarge', 'g5g.8xlarge', 'g5g.16xlarge', 'g5g.metal'], 'g4dn': ['g4dn.xlarge', 'g4dn.2xlarge', 'g4dn.4xlarge', 'g4dn.8xlarge', 'g4dn.16xlarge', 'g4dn.12xlarge', 'g4dn.metal'],
    'g4ad': ['g4ad.xlarge', 'g4ad.2xlarge', 'g4ad.4xlarge', 'g4ad.8xlarge', 'g4ad.16xlarge'], 'g3s': ['g3s.xlarge', 'g3.4xlarge', 'g3.8xlarge', 'g3.16xlarge'], 'f1': ['f1.2xlarge', 'f1.4xlarge', 'f1.16xlarge'], 'vt1': ['vt1.3xlarge', 'vt1.6xlarge', 'vt1.24xlarge'], 'Im4gn': ['Im4gn.large', 'Im4gn.xlarge', 'Im4gn.2xlarge', 'Im4gn.4xlarge', 'Im4gn.8xlarge', 'Im4gn.16xlarge'], 'Is4gen': ['Is4gen.medium', 'Is4gen.large', 'Is4gen.xlarge', 'Is4gen.2xlarge', 'Is4gen.4xlarge', 'Is4gen.8xlarge'], 'i4i': ['i4i.large', 'i4i.xlarge', 'i4i.2xlarge', 'i4i.4xlarge', 'i4i.8xlarge', 'i4i.16xlarge', 'i4i.32xlarge'],
    'i3': ['i3.large', 'i3.xlarge', 'i3.2xlarge', 'i3.4xlarge', 'i3.8xlarge', 'i3.16xlarge', 'i3.metal'], 'i3en': ['i3en.large', 'i3en.xlarge', 'i3en.2xlarge', 'i3en.3xlarge', 'i3en.6xlarge', 'i3en.12xlarge', 'i3en.24xlarge', 'i3en.metal'], 'd2': ['d2.xlarge', 'd2.2xlarge', 'd2.4xlarge', 'd2.8xlarge'], 'd3': ['d3.xlarge', 'd3.2xlarge', 'd3.4xlarge', 'd3.8xlarge'], 'd3en': ['d3en.xlarge', 'd3en.2xlarge', 'd3en.4xlarge', 'd3en.6xlarge', 'd3en.8xlarge', 'd3en.12xlarge'], 'h1': ['h1.2xlarge', 'h1.4xlarge', 'h1.8xlarge', 'h1.16xlarge']
  }

  AZURE_VM_SIZES = {
    'Av2-series': ['Standard_A1_v2', 'Standard_A2_v2', 'Standard_A4_v2', 'Standard_A8_v2', 'Standard_A2m_v2', 'Standard_A4m_v2', 'Standard_A8m_v2'], 'B-series': ['Standard_B1ls', 'Standard_B1s', 'Standard_B1ms', 'Standard_B2s', 'Standard_B2ms', 'Standard_B4ms', 'Standard_B8ms', 'Standard_B12ms', 'Standard_B16ms', 'Standard_B20ms'], 'DCsv2-series': ['Standard_DC1s_v2', 'Standard_DC2s_v2', 'Standard_DC4s_v2', 'Standard_DC8_v2'], 'Dv3-series': ['Standard_D2_v3', 'Standard_D4_v3', 'Standard_D8_v3', 'Standard_D16_v3', 'Standard_D32_v3', 'Standard_D48_v3', 'Standard_D64_v3'],
    'Dsv3-series': ['Standard_D2s_v3', 'Standard_D4s_v3', 'Standard_D8s_v3', 'Standard_D16s_v3', 'Standard_D32s_v3', 'Standard_D48s_v3', 'Standard_D64s_v3'], 'Dv4-series': ['Standard_D2_v4', 'Standard_D4_v4', 'Standard_D8_v4', 'Standard_D16_v4', 'Standard_D32_v4', 'Standard_D48_v4', 'Standard_D64_v4'], 'Dsv4-series': ['Standard_D2s_v4', 'Standard_D4s_v4', 'Standard_D8s_v4', 'Standard_D16s_v4', 'Standard_D32s_v4', 'Standard_D48s_v4', 'Standard_D64s_v4'], 'Dav4-series': ['Standard_D2a_v4', 'Standard_D4a_v4', 'Standard_D8a_v4', 'Standard_D16a_v4', 'Standard_D32a_v4', 'Standard_D48a_v4', 'Standard_D64a_v4', 'Standard_D96a_v4'],
    'Dasv4-series': ['Standard_D2as_v4', 'Standard_D4as_v4', 'Standard_D8as_v4', 'Standard_D16as_v4', 'Standard_D32as_v4', 'Standard_D48as_v4', 'Standard_D64as_v4', 'Standard_D96as_v4'], 'Ddv4-series': ['Standard_D2d_v4', 'Standard_D4d_v4', 'Standard_D8d_v4', 'Standard_D16d_v4', 'Standard_D32d_v4', 'Standard_D48d_v4', 'Standard_D64d_v4'], 'Ddsv4-series': ['Standard_D2ds_v4', 'Standard_D4ds_v4', 'Standard_D8ds_v4', 'Standard_D16ds_v4', 'Standard_D32ds_v4', 'Standard_D48ds_v4', 'Standard_D64ds_v4'], 'Dv5-series': ['Standard_D2_v5', 'Standard_D4_v5', 'Standard_D8_v5', 'Standard_D16_v5', 'Standard_D32_v5', 'Standard_D48_v5', 'Standard_D64_v5', 'Standard_D96_v5'],
    'Dsv5-series': ['Standard_D2s_v5', 'Standard_D4s_v5', 'Standard_D8s_v5', 'Standard_D16s_v5', 'Standard_D32s_v5', 'Standard_D48s_v5', 'Standard_D64s_v5', 'Standard_D96s_v5'], 'Ddv5-series': ['Standard_D2d_v5', 'Standard_D4d_v5', 'Standard_D8d_v5', 'Standard_D16d_v5', 'Standard_D32d_v5', 'Standard_D48d_v5', 'Standard_D64d_v5', 'Standard_D96d_v5'], 'Ddsv5-series': ['Standard_D2ds_v5', 'Standard_D4ds_v5', 'Standard_D8ds_v5', 'Standard_D16ds_v5', 'Standard_D32ds_v5', 'Standard_D48ds_v5', 'Standard_D64ds_v5', 'Standard_D96ds_v5'], 'Dasv5-series': ['Standard_D2as_v5', 'Standard_D4as_v5', 'Standard_D8as_v5', 'Standard_D16as_v5', 'Standard_D32as_v5', 'Standard_D48as_v5', 'Standard_D64as_v5', 'Standard_D96as_v5'],
    'Dadsv5-series': ['Standard_D2ads_v5', 'Standard_D4ads_v5', 'Standard_D8ads_v5', 'Standard_D16ads_v5', 'Standard_D32ads_v5', 'Standard_D48ads_v5', 'Standard_D64ads_v5', 'Standard_D96ads_v5'], 'DCasv5-series': ['Standard_DC2as_v5', 'Standard_DC4as_v5', 'Standard_DC8as_v5', 'Standard_DC16as_v5', 'Standard_DC32as_v5', 'Standard_DC48as_v5', 'Standard_DC64as_v5', 'Standard_DC96as_v5'], 'DCadsv5-series': ['Standard_DC2ads_v5', 'Standard_DC4ads_v5', 'Standard_DC8ads_v5', 'Standard_DC16ads_v5', 'Standard_DC32ads_v5', 'Standard_DC48ads_v5', 'Standard_DC64ads_v5', 'Standard_DC96ads_v5'], 'Fsv2-series': ['Standard_F2s_v2', 'Standard_F4s_v2', 'Standard_F8s_v2', 'Standard_F16s_v2', 'Standard_F32s_v2', 'Standard_F48s_v2', 'Standard_F64s_v2', 'Standard_F72s_v2'],
    'FX-series': ['Standard_FX4mds', 'Standard_FX12mds', 'Standard_FX24mds', 'Standard_FX36mds', 'Standard_FX48mds'], 'Dv2-series': ['Standard_D11_v2', 'Standard_D12_v2', 'Standard_D13_v2', 'Standard_D14_v2', 'Standard_D15_v2'], 'DSv2-series': ['Standard_DS11_v2', 'Standard_DS12_v2', 'Standard_DS13_v2', 'Standard_DS14_v2', 'Standard_DS15_v2'], 'Ev3-series': ['Standard_E2_v3', 'Standard_E4_v3', 'Standard_E8_v3', 'Standard_E16_v3', 'Standard_E20_v3', 'Standard_E32_v3', 'Standard_E48_v3', 'Standard_E64_v3', 'Standard_E64i_v3'], 'Esv3-series': ['Standard_E2s_v3', 'Standard_E4s_v3', 'Standard_E8s_v3', 'Standard_E16s_v3', 'Standard_E20s_v3', 'Standard_E32s_v3', 'Standard_E48s_v3', 'Standard_E64s_v3', 'Standard_E64is_v3'],
    'Eav4-series': ['Standard_E2a_v4', 'Standard_E4a_v4', 'Standard_E8a_v4', 'Standard_E16a_v4', 'Standard_E20a_v4', 'Standard_E32a_v4', 'Standard_E48a_v4', 'Standard_E64a_v4', 'Standard_E96a_v4'], 'Easv4-series': ['Standard_E2as_v4', 'Standard_E4as_v4', 'Standard_E8as_v4', 'Standard_E16as_v4', 'Standard_E20as_v4', 'Standard_E32as_v42', 'Standard_E48as_v4', 'Standard_E64as_v42', 'Standard_E96as_v4'], 'Edv4-series': ['Standard_E2d_v4', 'Standard_E4d_v4', 'Standard_E8d_v4', 'Standard_E16d_v4', 'Standard_E20d_v4', 'Standard_E32d_v4', 'Standard_E48d_v4', 'Standard_E64d_v4'], 'Edsv4-series': ['Standard_E2ds_v4', 'Standard_E4ds_v4', 'Standard_E8ds_v4', 'Standard_E16ds_v4', 'Standard_E20ds_v4', 'Standard_E32ds_v4', 'Standard_E48ds_v4', 'Standard_E64ds_v4', 'Standard_E80ids_v4'],
    'Ev4-series': ['Standard_E2_v4', 'Standard_E4_v4', 'Standard_E8_v4', 'Standard_E16_v4', 'Standard_E20_v4', 'Standard_E32_v4', 'Standard_E48_v4', 'Standard_E64_v4'], 'Esv4-series': ['Standard_E2s_v4', 'Standard_E4s_v4', 'Standard_E8s_v4', 'Standard_E16s_v4', 'Standard_E20s_v4', 'Standard_E32s_v4', 'Standard_E48s_v4', 'Standard_E64s_v4', 'Standard_E80is_v4'], 'Ev5-series': ['Standard_E2_v5', 'Standard_E4_v5', 'Standard_E8_v5', 'Standard_E16_v5', 'Standard_E20_v5', 'Standard_E32_v5', 'Standard_E48_v5', 'Standard_E64_v5', 'Standard_E96_v5', 'Standard_E104i_v5'], 'Esv5-series': ['Standard_E2s_v5', 'Standard_E4s_v5', 'Standard_E8s_v5', 'Standard_E16s_v5', 'Standard_E20s_v5', 'Standard_E32s_v5', 'Standard_E48s_v5', 'Standard_E64s_v5', 'Standard_E96s_v5', 'Standard_E104is_v5'],
    'Edv5-series': ['Standard_E2d_v5', 'Standard_E4d_v5', 'Standard_E8d_v5', 'Standard_E16d_v5', 'Standard_E20d_v5', 'Standard_E32d_v5', 'Standard_E48d_v5', 'Standard_E64d_v5', 'Standard_E96d_v5', 'Standard_E104id_v5'], 'Edsv5-series': ['Standard_E2ds_v5', 'Standard_E4ds_v5', 'Standard_E8ds_v5', 'Standard_E16ds_v5', 'Standard_E20ds_v5', 'Standard_E32ds_v5', 'Standard_E48ds_v5', 'Standard_E64ds_v5', 'Standard_E96ds_v5', 'Standard_E104ids_v5'], 'Easv5-series': ['Standard_E2as_v5', 'Standard_E4as_v5', 'Standard_E8as_v5', 'Standard_E16as_v5', 'Standard_E20as_v5', 'Standard_E32as_v5', 'Standard_E48as_v5', 'Standard_E64as_v5', 'Standard_E96as_v5'], 'ECasv5-series': ['Standard_EC2as_v5', 'Standard_EC4as_v5', 'Standard_EC8as_v5', 'Standard_EC16as_v5', 'Standard_EC20as_v5', 'Standard_EC32as_v5', 'Standard_EC48as_v5', 'Standard_EC64as_v5', 'Standard_EC96as_v5'],
    'ECadsv5-series': ['Standard_E2ads_v5', 'Standard_E4ads_v5', 'Standard_E8ads_v5', 'Standard_E16ads_v5', 'Standard_E20ads_v5', 'Standard_E32ads_v5', 'Standard_E48ads_v5', 'Standard_E64ads_v5', 'Standard_E96ads_v5'], 'M-series': ['Standard_M8ms', 'Standard_M16ms', 'Standard_M32ts', 'Standard_M32ls', 'Standard_M32ms', 'Standard_M64s', 'Standard_M64ls', 'Standard_M64ms', 'Standard_M128s', 'Standard_M128ms', 'Standard_M64', 'Standard_M64m', 'Standard_M128', 'Standard_M128m'], 'Msv2': ['Standard_M32ms_v2', 'Standard_M64s_v2', 'Standard_M64ms_v2', 'Standard_M128s_v2', 'Standard_M128ms_v2', 'Standard_M192is_v2', 'Standard_M192ims_v2'], 'Mdsv2': ['Standard_M32dms_v2', 'Standard_M64ds_v2', 'Standard_M64dms_v2', 'Standard_M128ds_v2', 'Standard_M128dms_v2', 'Standard_M192ids_v2', 'Standard_M192idms_v2'],
    'Mv2-series': ['Standard_M208ms_v2', 'Standard_M208s_v2', 'Standard_M416ms_v2', 'Standard_M416s_v2'], 'Lsv2-series': ['Standard_L8s_v2', 'Standard_L16s_v2', 'Standard_L32s_v2', 'Standard_L48s_v2', 'Standard_L64s_v2', 'Standard_L80s_v2'], 'NC-series': ['Standard_NC6', 'Standard_NC12', 'Standard_NC24', 'Standard_NC24r'], 'NCv2-series': ['Standard_NC6s_v2', 'Standard_NC12s_v2', 'Standard_NC24s_v2', 'Standard_NC24rs_v2'], 'NCv3-series': ['Standard_NC6s_v3', 'Standard_NC12s_v3', 'Standard_NC24s_v3', 'Standard_NC24rs_v3'], 'NCasT4_v3-series': ['Standard_NC4as_T4_v3', 'Standard_NC8as_T4_v3', 'Standard_NC16as_T4_v3', 'Standard_NC64as_T4_v3'], 'NDasrA100_v4-series': ['Standard_ND96asr_v4'], 'NDm_A100_v4-series': ['Standard_ND96amsr_A100_v4'], 'ND-series': ['Standard_ND6s', 'Standard_ND12s', 'Standard_ND24s', 'Standard_ND24rs'],
    'NDv2-series': ['Standard_ND40rs_v2'], 'NV-series': ['Standard_NV6', 'Standard_NV12', 'Standard_NV24'], 'NVv3-series': ['Standard_NV12s_v3', 'Standard_NV24s_v3', 'Standard_NV48s_v3'], 'NVv4-series': ['Standard_NV4as_v4', 'Standard_NV8as_v4', 'Standard_NV16as_v4', 'Standard_NV32as_v4'], 'NP-series': ['Standard_NP10s', 'Standard_NP20s', 'Standard_NP40s'], 'H-series': ['Standard_H8', 'Standard_H16', 'Standard_H8m', 'Standard_H16m', 'Standard_H16r', 'Standard_H16mr'], 'HB-series': ['Standard_HB60rs'], 'HBv2-series': ['Standard_HB120rs_v2'], 'HBv3-series': ['Standard_HB120rs_v3', 'Standard_HB120-96rs_v3', 'Standard_HB120-64rs_v3', 'Standard_HB120-32rs_v3', 'Standard_HB120-16rs_v3'], 'HC-series': ['Standard_HC44rs'], 'D-series': ['Standard_D1', 'Standard_D2', 'Standard_D3', 'Standard_D4', 'Standard_D11', 'Standard_D12', 'Standard_D13', 'Standard_D14'],
    'DC-series': ['Standard_DC2s', 'Standard_DC4s'], 'DS-series': ['Standard_DS1', 'Standard_DS2', 'Standard_DS3', 'Standard_DS4', 'Standard_DS11', 'Standard_DS12', 'Standard_DS13', 'Standard_DS14'], 'Ls-series': ['Standard_L4s', 'Standard_L8s', 'Standard_L16s', 'Standard_L32s'], 'GS-series': ['Standard_GS1', 'Standard_GS2', 'Standard_GS3', 'Standard_GS4', 'Standard_GS5'], 'G-series': ['Standard_G1', 'Standard_G2', 'Standard_G3', 'Standard_G4', 'Standard_G5'],
  }

  DEFAULT_OPTIONS = {
    custom: true,
    placeholder: '',
    required: true,
    visible: true,
    id: nil,
    choices: [],
    action: 'create',
    fields: [],
    position: nil,
    name: nil,
    hint: '',
    nodegroup_skip: false,
    parent_id: nil,
    field_options: {}
  }

  def service_items
    WorkspaceStrategies::Helpers::OrchestrationData.fetch(:service_items, self)
  end

  # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize, Metrics/MethodLength
  def base_service_items
    items = {
      okta: {
        name: 'Employee Onboarding - Okta',
        description: "This is a sample request to demonstrate the use of the Orchestration apps to automate an onboarding request in Okta\n",
        short_description: 'Sample request to onboard an employee in Okta',
        icon_name: 'newhire',
        additional_items: {
          'Microsoft Office 2013' => false,
          'Apple MacBook' => false,
          'ID Card' => false,
          'Workstation Setup' => false,
          'Email Access' => false,
          'Payroll Setup' => false
        },
        fields: [
          {
            label: 'Employee First Name',
            field_type: :custom_text,
            type: :text,
            required: true,
            field_options: { 'bot_question' => 'Employee First Name', 'visible_in_portal' => 'true' }
          },
          {
            label: 'Employee Last Name',
            field_type: :custom_text,
            type: :text,
            required: true,
            field_options: { 'bot_question' => 'Employee Last Name', 'visible_in_portal' => 'true' }
          },
          {
            label: 'Job Title',
            field_type: :custom_text,
            type: :text,
            required: true
          },
           {
            label: 'Employee Type',
            choices: [ { value: 'Full Time', position: 1 }, { value: 'Part Time', position: 2 } ],
            type: :dropdown,
            field_type: :custom_dropdown,
            required: true
          },
          {
            label: 'Mobile',
            field_type: :custom_number,
            type: :number
          },
          {
            label: 'Location',
            field_type: :custom_text,
            type: :text,
            field_options: {'bot_question' => 'Location', 'visible_in_portal' => 'true'}
          }
        ]
      },
      azure: {
        name: 'Employee Onboarding - Azure AD',
        description: "This is a sample request to demonstrate the use of the Orchestration apps to automate an onboarding request in Azure Active Directory\n" ,
        short_description: 'Sample request to onboard an employee in Azure AD',
        icon_name: 'azuread_si',
        additional_items: {
          'Microsoft Office 2013' => false,
          'Apple MacBook' => false,
          'ID Card' => false,
          'Workstation Setup' => false,
          'Email Access' => false,
          'Payroll Setup' => false
        },
        fields: [
          {
            label: 'Employee First Name',
            field_type: :custom_text,
            col_type: 'text',
            column_name: 'string_ri_01',
            field_options: {"bot_question":'Employee First Name', "visible_in_portal":'true'}
          },
          {
            label: 'Employee Last Name',
            field_type: :custom_text,
            col_type: 'text',
            column_name: 'string_ri_02',
            field_options: {"bot_question":'Employee Last Name', "visible_in_portal":'true'}
          },
          {
            label: 'Job Title',
            field_type: :custom_text,
            col_type: 'text',
            column_name: 'string_ri_03',
            field_options: {"bot_question":'Job Title', "visible_in_portal":'true'}
          },
          {
            label: 'Location',
            field_type: :custom_text,
            col_type: 'text',
            column_name: 'string_ri_05',
            field_options: {"bot_question":'Location', "visible_in_portal":'true'}
          }
        ]
      },
      awslamda: {
        name: 'Invoke Lambda function - AWS Lamda',
        short_description: 'Sample item to demonstrate the use of the AWS Lambda orchestration app to invoke a lambda function',
        description: 'Sample item to demonstrate the use of the AWS Lambda orchestration app to invoke a lambda function',
        icon_name: 'awslamda_si',
        fields: [
          {
            label: 'Region',
            choices: [ { value: 'sa-east-1', position: 1 }, { value: 'me-south-1', position: 2 }, { value: 'eu-north-1', position: 3 }, { value: 'eu-west-3', position: 4 }, { value: 'eu-west-1', position: 4 }],
            field_type: :custom_dropdown,
            required: true
          }
        ]
      },
      microsoftad: {
        name: 'Employee Onboarding - MS Active Directory',
        short_description: 'Sample request to onboard an employee in MS Active Directory',
        icon_name: 'microsoftad_si',
        description: 'This is a sample request to demonstrate the use of the Orchestration apps to automate an onboarding request in MS Active Directory',
        fields: [
          {
            label: 'Employee First Name',
            field_type: :custom_text,
            col_type: 'text',
            column_name: 'string_ri_01',
            field_options: {"bot_question":'Employee First Name', "visible_in_portal":'true'}
          },
          {
            label: 'Employee Last Name',
            field_type: :custom_text,
            col_type: 'text',
            column_name: 'string_ri_02',
            field_options: {"bot_question":'Employee Last Name', "visible_in_portal":'true'}
          },
          {
            label: 'Job Title',
            field_type: :custom_text,
            col_type: 'text',
            column_name: 'string_ri_03',
            field_options: {"bot_question":'Job Title', "visible_in_portal":'true'}
          },
          {
            label: 'Location',
            field_type: :custom_text,
            col_type: 'text',
            column_name: 'string_ri_05',
            field_options: {"bot_question":'Location', "visible_in_portal":'true'}
          }
        ]
      },
      zoom: {
        name:'Sample - Zoom Pro User Provisioning Request' ,
        description:'This is a sample service item to to demonstrate the use of the Zoom orchestration app to upgrade a user account from Basic to Pro in Zoom.',
        short_description: 'Sample service item to Request Access for Zoom Pro .',
        icon_name: 'zoompro_si',
        fields: []
      },
      azure_cloud: [
        {
          name: 'Power on Azure VM',
          description: 'Sample item to demonstrate the use case to power on an Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
          short_description: 'Sample item to demonstrate the use case to power on an Azure VM.',
          icon_name: 'power-on-azure-vm',
          fields: [
            {
              label: 'Azure VM Name',
              field_type: :custom_lookup_bigint,
              placeholder: 'Enter Azure VM Name',
              field_options: {
                bot_question: 'Azure VM Name',
                visible_in_portal: 'true',
                data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
                conditions:[
                  {
                    name: 'ci_type_id',
                    operator: 'is',
                    value: ci_type_id[:azure_vm]
                  }
                ].to_json,
                link: '/lookup_choices'
              }
            }
          ]
        },
        {
          name: 'Power off Azure VM',
          description: 'Sample item to demonstrate the use case to Power Off Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
          short_description: 'Sample item to demonstrate the use case to Power Off Azure VM.',
          icon_name: 'power-off-azure-vm',
          fields: [
            {
              label: 'Azure VM Name',
              field_type: :custom_lookup_bigint,
              placeholder: 'Enter Azure VM Name',
              field_options: {
                bot_question: 'Azure VM Name',
                visible_in_portal: 'true',
                data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
                conditions: [
                  {
                    name: 'ci_type_id',
                    operator: 'is',
                    value: ci_type_id[:azure_vm]
                  }
                ].to_json,
                link: '/lookup_choices'
              }
            }
          ]
        },
        {
          name: 'Decommission Azure VM',
          description: 'Sample item to demonstrate the use case to decommission Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
          short_description: 'Sample item to demonstrate the use case to decommission Azure VM.',
          icon_name: 'decommission-azure-vm',
          fields: [
            {
              label: 'Azure VM Name',
              field_type: :custom_lookup_bigint,
              placeholder: 'Enter Azure VM Name',
              field_options: {
                bot_question: 'Azure VM NAme',
                visible_in_portal: 'true',
                data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
                conditions: [
                  {
                    name: 'ci_type_id',
                    operator: 'is',
                    value: ci_type_id[:azure_vm]
                  }
                ].to_json,
                link: '/lookup_choices'
              }
            }
          ]
        },
        {
          name: 'Resize Azure VM',
          description: 'Sample item to demonstrate the use case to Resize Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
          short_description: 'Sample item to demonstrate the use case to Resize Azure VM.',
          icon_name: 'resize-azure-vm-size',
          fields: [
            {
              label: 'Azure VM Name',
              placeholder: 'Enter Azure VM Name',
              position: 1,
              field_type: :custom_lookup_bigint,
              field_options: {
                bot_question:'Azure VM',
                visible_in_portal:'true',
                data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
                conditions: [
                  {
                    name: 'ci_type_id',
                    operator: 'is',
                    value: ci_type_id[:azure_vm]
                  }
                ].to_json,
                link: '/lookup_choices'
              }
            },
            {
              field_type: :custom_dropdown,
              position: 2,
              visible: true,
              label: 'VM Series',
              type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
              field_options: {
                visible_in_portal: 'true',
                dependent: 'true'
              },
              choices: get_level1_choices(AZURE_VM_SIZES),
              fields: [
                {
                  position: 1,
                  visible: 'true',
                  label: 'VM Size',
                  type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
                  field_options: {
                    visible_in_portal: 'true',
                    dependent: 'true'
                  },
                  choices: get_level2_choices(AZURE_VM_SIZES),
                  fields: [],
                  regex: {},
                  hint: nil
                }
              ],
              regex: {},
              hint: nil
            }
          ]
        }
      ]
    }
    aws_cloud = [
      {
        name: 'Power on AWS EC2 Instance',
        description: 'Sample item to demonstrate the use case to power on an AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
        short_description: 'Sample item to demonstrate the use case to power on an EC2 Instance.',
        icon_name: 'power-on-aws-vm',
        fields: [
          {
            label: 'EC2 Instance Name',
            placeholder: 'Enter EC2 Instance Name',
            field_type: :custom_lookup_bigint,
            field_options: {
              "bot_question":'EC2 Instance Name',
              "visible_in_portal":'true',
              "data_source": LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              "conditions":[
                {
                  "name":'ci_type_id',
                  "operator":'is',
                  "value": ci_type_id[:aws_vm]
                }
              ].to_json,
              "link": 'lookup_choices'
            }
          }
        ]
      },
      {
        name: 'Power off AWS EC2 Instance',
        description: 'Sample item to demonstrate the use case to Power Off AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
        short_description: 'Sample item to demonstrate the use case to Power Off AWS EC2 Instance.',
        icon_name: 'power-off-aws-vm',
        fields: [
          {
            label: 'EC2 Instance Name',
            placeholder: 'Enter EC2 Instance Name',
            field_type: :custom_lookup_bigint,
            field_options: {
              "bot_question":'EC2 Instance Name',
              "visible_in_portal":'true',
              "data_source": LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              "conditions":[
                {
                  "name":'ci_type_id',
                  "operator":'is',
                  "value": ci_type_id[:aws_vm]
                }
              ].to_json,
              "link": 'lookup_choices'
            }
          }
        ]
      },
      {
        name: 'Decommission AWS EC2 Instance',
        description: 'Sample item to demonstrate the use case to decommission AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
        short_description: 'Sample item to demonstrate the use case to decommission AWS EC2 Instance.',
        icon_name: 'decommission-aws-vm',
        fields: [
          {
            label: 'EC2 Instance Name',
            placeholder: 'Enter EC2 Instance Name',
            field_type: :custom_lookup_bigint,
            field_options: {
              bot_question:'EC2 Instance Name',
              visible_in_portal:'true',
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions:[
                {
                  name:'ci_type_id',
                  operator:'is',
                  value: ci_type_id[:aws_vm]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
        {
          name: 'Resize AWS EC2 Instance',
          description: 'Sample item to demonstrate the use case to Resize AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
          short_description: 'Sample item to demonstrate the use case to Resize AWS EC2 Instance.',
          icon_name: 'resize-aws-vm-size',
          fields: [
            {
              label: 'EC2 Instance Name',
              placeholder: 'Enter EC2 Instance Name',
              position: 1,
              field_type: :custom_lookup_bigint,
              field_options: {
                bot_question:'EC2 Instance Name',
                visible_in_portal:'true',
                data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
                conditions:[
                  {
                    name:'ci_type_id',
                    operator:'is',
                    value: ci_type_id[:aws_vm]
                  }
                ].to_json,
                link: '/lookup_choices'
              }
            },
            {
              field_type: :custom_dropdown,
              position: 2,
              visible: true,
              label: 'Instance Family',
              type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
              field_options: {
                visible_in_portal: 'true',
                dependent: 'true'
              },
              choices: get_level1_choices(AWS_INSTANCE_TYPES),
              fields: [
                {
                  position: 1,
                  visible: true,
                  label: 'Instance Type',
                  type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
                  field_options: {
                    visible_in_portal: 'true',
                    dependent: 'true'
                  },
                  choices: get_level2_choices(AWS_INSTANCE_TYPES),
                  fields: [],
                  regex: {},
                  hint: nil
                }
              ],
              regex: {},
              hint: nil
            }
          ]
        },
      {
        name: 'Request a new AWS EC2 Instance',
        description: 'Sample item to demonstrate the use case to request a new AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
        short_description: 'Sample item to demonstrate the use case to Request a new AWS EC2 Instance.',
        icon_name: 'request-new-aws-vm',
        fields: [
          {
            label: 'AWS Image Name',
            position: 1,
            placeholder: 'Enter Image Name',
            field_type: :custom_lookup_bigint,
            field_options: {
              bot_question: 'AWS Image Name',
              visible_in_portal:'true',
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name:'ci_type_id',
                  operator:'is',
                  value: ci_type_id[:aws_image]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          },
          {
            field_type: :custom_dropdown,
            position: 2,
            visible: true,
            label: 'Instance Family',
            type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
            field_options: {
              visible_in_portal: 'true',
              dependent: 'true'
            },
            choices: get_level1_choices(AWS_INSTANCE_TYPES),
            fields: [
              {
                position: 1,
                visible: true,
                label: 'Instance Type',
                type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
                field_options: {
                  visible_in_portal: 'true',
                  dependent: 'true'
                },
                choices: get_level2_choices(AWS_INSTANCE_TYPES),
                fields: [],
                regex: {},
                hint: nil
              }
            ],
            regex: {},
            hint: nil
          }
        ]
      },
      {
        name: 'Delete AWS Disk',
        description: 'Sample item to demonstrate the use case to delete AWS Disk. AWS disks are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
        short_description: 'Sample item to demonstrate the use case to delete AWS Disk.',
        icon_name: 'delete-aws-disk',
        visibility: :published,
        fields: [
          {
            label: 'AWS Disk Name',
            placeholder: 'Enter AWS Disk Name',
            field_type: :custom_lookup_bigint,
            field_options: {
              bot_question: 'AWS Disk Name',
              visible_in_portal: 'true',
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: 'ci_type_id',
                  operator: 'is',
                  value: ci_type_id[:aws_disk]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      }
    ]
    items[:aws] = aws_cloud
    items[:azure_cloud] << {
      name: 'Request a new Azure VM',
      description: 'Sample item to demonstrate the use case to Request new Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
      short_description: 'Sample item to demonstrate the use case to Request new Azure VM.',
      icon_name: 'request-new-azure-vm',
      fields: [
        {
          label: 'Virtual Machine Name',
          placeholder: 'Enter Virtual Machine Name',
          field_type: :custom_text,
          position: 1,
          type: :text,
          required: true,
          field_options: { 'bot_question' => 'Virtual Machine Name', 'visible_in_portal' => 'true' }
        },
        {
          label: 'Computer Name',
          placeholder: 'Enter Computer Name',
          field_type: :custom_text,
          position: 2,
          type: :text,
          required: true,
          field_options: { 'bot_question' => 'Computer Name', 'visible_in_portal' => 'true' }
        },
        {
          label: 'Admin Username',
          placeholder: 'Enter Admin Username',
          position: 3,
          field_type: :custom_text,
          type: :text,
          required: true,
          field_options: { 'bot_question' => 'Admin Username', 'visible_in_portal' => 'true' }
        },
        {
          label: 'Admin Password',
          placeholder: 'Enter Admin Password',
          field_type: :custom_text,
          position: 4,
          type: :text,
          required: true,
          field_options: { 'bot_question' => 'Admin Password', 'visible_in_portal' => 'true' }
        },
        {
          field_type: :custom_dropdown,
          position: 5,
          visible: 'true',
          label: 'VM Series',
          type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
          field_options: {
            visible_in_portal: 'true',
            dependent: 'true'
          },
          choices: get_level1_choices(AZURE_VM_SIZES),
          fields: [
            {
              position: 1,
              visible: true,
              label: 'VM Size',
              type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
              field_options: {
                visible_in_portal: 'true',
                dependent: 'true'
              },
              choices: get_level2_choices(AZURE_VM_SIZES),
              fields: [],
              regex: {},
              hint: nil
            }
          ],
          regex: {},
          hint: nil
        },

        {
          label: 'Azure Image Name',
          placeholder: 'Enter Azure Image Name',
          position: 6,
          field_type: :custom_lookup_bigint,
          field_options: {
            bot_question: 'Azure Image',
            visible_in_portal: 'true',
            data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
            conditions:[
              {
                name: 'ci_type_id',
                operator: 'is',
                value: ci_type_id[:azure_image]
              }
            ].to_json,
            link: '/lookup_choices'
          }
        },
        {
          label: 'Azure Network Interface Name',
          placeholder: 'Enter Network Interface Name',
          position: 7,
          field_type: :custom_lookup_bigint,
          field_options: {
            bot_question: 'Azure Network Interface',
            visible_in_portal: 'true',
            data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
            conditions:[
              {
                name: 'ci_type_id',
                operator: 'is',
                value: ci_type_id[:azure_network_interface]
              }
            ].to_json,
            link: '/lookup_choices'
          }
        }
      ]
    }
    items[:azure_cloud] << {
      name: 'Delete Azure Disk',
      description: 'Sample item to demonstrate the use case to delete a Azure disk. Azure disks are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
      short_description: 'Sample item to demonstrate the use case to delete an Azure disk.',
      icon_name: 'delete-azure-disk',
      visibility: :published,
      fields: [
        {
          label: 'Azure Disk Name',
          field_type: :custom_lookup_bigint,
          placeholder: 'Enter Azure Disk Name',
          field_options: {
            bot_question: 'Azure Disk Name',
            visible_in_portal: 'true',
            data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
            conditions: [
              {
                name: 'ci_type_id',
                operator: 'is',
                value: ci_type_id[:azure_disk]
              }
            ].to_json,
            link: '/lookup_choices'
          }
        }
      ]
    }
    items[:aws_discovery] = [
      {
        name: "Stop Instance - AWS",
        description: "<p>Stop Instance in AWS</p>\n",
        short_description: "Stop Instance in AWS",
        icon_name: "aws-stop-instance",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_vm]
                }
             ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Start Instance - AWS",
        description: "<p>Start Instance in AWS</p>\n",
        short_description: "Start Instance in AWS",
        icon_name: "aws-start-instance",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_vm]
                }
             ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Reboot Instance - AWS",
        description: "<p>Reboot Instance in AWS</p>\n",
        short_description: "Reboot Instance in AWS",
        icon_name: "aws-reboot-instance",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_vm]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Terminate Instance - AWS",
        description: "<p>Terminate Instance in AWS</p>\n",
        short_description: "Terminate Instance in AWS",
        icon_name: "aws-terminate-instance",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_vm]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: 'Resize Instance - AWS',
        description: '<p>Resize Instance in AWS</p>',
        short_description: 'Resize Instance in AWS',
        icon_name: 'aws-update-resource',
        visibility: :published,
        fields: [
          {
            label: 'Asset',
            placeholder: 'Search asset from inventory',
            position: 1,
            field_type: :custom_lookup_bigint,
            field_options: {
              bot_question:'EC2 Instance Name',
              visible_in_portal:'true',
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions:[
                {
                  name:'ci_type_id',
                  operator:'is',
                  value: ci_type_id[:aws_vm]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          },
          {
            field_type: :custom_dropdown,
            position: 2,
            visible: true,
            label: 'Instance Family',
            type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
            field_options: {
              visible_in_portal: 'true',
              dependent: 'true'
            },
            choices: get_level1_choices(AWS_INSTANCE_TYPES),
            fields: [
              {
                position: 1,
                visible: true,
                label: 'Instance Type',
                required: true,
                type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
                field_options: {
                  visible_in_portal: 'true',
                  dependent: 'true'
                },
                choices: get_level2_choices(AWS_INSTANCE_TYPES),
                fields: [],
                regex: {},
                hint: nil
              }
            ],
            regex: {},
            hint: nil
          }
        ]
      },
      {
        name: "Delete Disk - AWS ",
        description: "<p>Delete Disk in AWS</p>\n",
        short_description: "Delete Disk in AWS",
        icon_name: "aws-delete-resource",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_disk]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Delete Image - AWS ",
        description: "<p>Delete Image in AWS</p>\n",
        short_description: "Delete Image in AWS",
        icon_name: "aws-delete-resource",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_image]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Delete Security Group - AWS ",
        description: "<p>Delete Security Group in AWS</p>\n",
        short_description: "Delete Security Group in AWS",
        icon_name: "aws-delete-resource",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_security_group]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Delete Key Pair - AWS ",
        description: "<p>Delete Key Pair in AWS</p>\n",
        short_description: "Delete Key Pair in AWS",
        icon_name: "aws-delete-resource",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_key_pair]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Delete Subnet - AWS ",
        description: "<p>Delete Subnet in AWS</p>\n",
        short_description: "Delete Subnet in AWS",
        icon_name: "aws-delete-resource",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_subnet]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Delete VPC - AWS ",
        description: "<p>Delete VPC in AWS</p>\n",
        short_description: "Delete VPC in AWS",
        icon_name: "aws-delete-resource",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_vpc]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Detach Disk - AWS ",
        description: "<p>Detach Disk in AWS</p>\n",
        short_description: "Detach Disk in AWS",
        icon_name: "aws-detach-resource",
        visibility: :published,
        fields: [
          {
            label: "Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_disk]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          }
        ]
      },
      {
        name: "Attach Disk - AWS",
        description: "<p>Attach Disk in AWS</p>\n",
        short_description: "Attach Disk in AWS",
        icon_name: "aws-attach-resource",
        visibility: :published,
        fields: [
          {
            label: "Target Instance Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_vm]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          },
          {
            label: "Disk Asset",
            field_type: :custom_lookup_bigint,
            placeholder: "Search asset from inventory",
            field_options: {
              visible_in_portal: "true",
              data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets],
              conditions: [
                {
                  name: "ci_type_id",
                  operator: "is",
                  value: ci_type_id[:aws_disk]
                }
              ].to_json,
              link: '/lookup_choices'
            }
          },
          {
            label: "Device Name",
            field_type: :custom_text,
            placeholder: "Recommended device names for Linux: /dev/sda1 for root volume. /dev/sd[f-p] for data volumes.",
            field_options: {
              visible_in_portal: "true",
              data_source: nil,
              link: nil
            }
          }
        ]
      }
    ] if Account.current.itam_deprecated_cloud_actions?
    items
  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize, Metrics/MethodLength

  def workflows
    WorkspaceStrategies::Helpers::OrchestrationData.fetch(:workflows, self)
  end

  # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize, Metrics/MethodLength
  def base_workflows
    service_items = base_service_items
    items = {
    okta: [
      {
        name: 'Sample Employee Onboarding -Okta', description: 'This is a sample workflow to demonstrate the use of the Orchestration apps to automate an onboarding request in Okta',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 1, module_id: 1,
        additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 70001 => {c: '3', r: '1'}, 20002 => {c: '3', r: '2'}, 70002 => {c: '4', r: '2'}, 70003 => {c: '4', r: '4'}, 70004 => {c: '6', r: '4'}, 40002 => {c: '8', r: '4'}, 20003 => {c: '5', r: '4'}, 20004 => {c: '7', r: '4'}, 20005 => {c: '4', r: '3'}},
        events:
        [
          {
            wf_node: 1,
            data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
            flow: { 1 => 20001, 20001 => {1 => 70001}, 70001 => 2 },
            label: "#{sr_name.capitalize} is raised",
            nodes: [
              {
                wf_node: 20001,
                data: { any: [ {evaluate_on: 'ticket', name: 'requested_catalog_items', parent_value: '', multilevel_key: 'Ticket fields', operator: 'includes_any', value: [catalog_items_id[service_items[:okta][:name]]], subconditions: {}} ]},
                label: 'Ticket fields.requested items includes any sample employee on-boarding - okta'
              },
              {
                wf_node: 70001,
                data: { name: 'trigger_app', value: 'getUserWithLogin', orch_configs: @configs, params: {'login' => "#{get_placeholder(data_ids[service_items[:okta][:name]], "employee_first_name")}.#{get_placeholder(data_ids[service_items[:okta][:name]], "employee_last_name")}@<Enter your Okta Domain Name here .>"}, app_name: 'okta_-_orch', label_id: '1'},
                label: 'Get User Details',
                additional_config: {type: 2}
              }
            ]
          },
          {
            wf_node: 2,
            data: {performer: {'type' => '3'}, events: []},
            flow: { 2 => 20002, 20002 => {1 => 70002}, 70002 => 3 },
            label: 'Orchestration Listener',
            additional_config: {visible: 0, type: 2},
            nodes: [
              {
                wf_node: 20002,
                data: {any: [{evaluate_on: '70001', name: 'meta.system_message', parent_type: 'orchestration', parent_value: '70001', multilevel_key: 'A1 - Get User Details', operator: 'contains', value: 'not found'}]},
                label: 'User does not already exist?'
              },
              {
                wf_node: 70002,
                data: { name: 'trigger_app', value: 'createUserWithPassword', orch_configs: @configs, params: {'profile_first_name' => "#{get_placeholder(data_ids[service_items[:okta][:name]], "employee_first_name")}", 'profile_last_name' => "#{get_placeholder(data_ids[service_items[:okta][:name]], "employee_last_name")}", 'profile_email' => "#{get_placeholder(data_ids[service_items[:okta][:name]], "employee_first_name")}.#{get_placeholder(data_ids[service_items[:okta][:name]], "employee_last_name")}@<Enter your Okta Domain Name here .>", 'profile_login' => "#{get_placeholder(data_ids[service_items[:okta][:name]], "employee_first_name")}.#{get_placeholder(data_ids[service_items[:okta][:name]], "employee_last_name")}@<Enter your Okta Domain Name here .>", 'profile_mobile_phone' => "#{get_placeholder(data_ids[service_items[:okta][:name]], "mobile")}", 'credentials_password_value' => '<Enter your password here .>', 'profile_title' => "#{get_placeholder(data_ids[service_items[:okta][:name]], "job_title")}"}, app_name: 'okta_-_orch', label_id: '2'},
                label: 'Create User',
                additional_config: {type: 2}
              }
            ]
          },
          {
            wf_node: 3,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, events: []},
            flow: {3 => 20005, 70003 => 4, 20005 => {0 => 70003}},
            additional_config: {visible: 0, type: 2},
            nodes: [
              {
                label: 'Get Group Details',
                wf_node: 70003,
                data: {name: 'trigger_app', value: 'getGroupByName', orch_configs: @configs, params: {'name' => "#{get_placeholder(data_ids[service_items[:okta][:name]], "job_title")}"}, app_name: 'okta_-_orch', label_id: '3'},
                additional_config: {type: 2}
              },
              {
                label: 'Create User Failed?',
                 wf_node: 20005,
                data: {any: [{evaluate_on: '70002', name: 'meta.system_message', parent_type: 'orchestration', parent_value: '70002', multilevel_key: 'A2 - Create User', operator: 'does_not_contain', value: 'success'}]}
              }
            ]
          },
          {
            wf_node: 4,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, events: []},
            flow: {4 => 20003, 20003 => {1 => 70004}, 70004 => 5},
            additional_config: {visible: 0, type: 2},
            nodes: [
              {
                label: 'Add User to Group',
                wf_node: 70004,
                data: {name: 'trigger_app', value: 'addUserToGroup', orch_configs: @configs, params: {'id' => '{{A3.id}}', 'user_id' => '{{A2.id}}'}, app_name: 'okta_-_orch', label_id: '4'},
                additional_config: {type: 2}
              },
              {
                label: 'Group Returned?',
                wf_node: 20003,
                data: {any: [{evaluate_on: '70003', name: 'id', parent_type: 'orchestration', parent_value: '70003', multilevel_key: 'A3 - Get Group Details', multilevel_label: 'A3.id', operator: 'is_not_empty'}]}
              }
            ]
          },
          {
            wf_node: 5,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, events: []},
            flow: {5 => 20004, 20004 => {1 => 40002}},
            additional_config: {visible: 0, type: 2},
            nodes: [
              {
                label: 'Resolve Ticket/ Notify Requester',
                wf_node: 40002,
                data: {target: 'ticket', actions: [{name: 'status', value: '4'}, {name: 'send_email_to_requester', email_subject: 'Onboarding Request for {{A2.displayName}} complete',
                    email_body: "<p style=''><span style='font-size: 14px;'>Successfully added </span><span style=''>{{A2.displayName}} to the group </span><span style=''>{{A3.displayName}}</span></p>\n"}]}
              },
              {
                label: 'A4.Status_Code is 2xx',
                wf_node: 20004,
                data: {any: [{evaluate_on: '70004', name: 'meta.status_code', parent_type: 'orchestration', parent_value: '70004', multilevel_key: 'A4 - Add User to Group', operator: 'greater_than_or_eql', value: '200'}, {evaluate_on: '70004', name: 'meta.status_code', parent_type: 'orchestration', parent_value: '70004', multilevel_key: 'A4 - Add User to Group', operator: 'less_than', value: '300'}]}
              }
            ]
          }
        ]
      }
    ],
      azure: [
        {
        name: 'Sample Employee Onboarding - Azure AD',
        description: 'This is a sample workflow to demonstrate the use of the Orchestration apps to automate an onboarding request in Azure AD',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 1, module_id: 1,
        additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 70001 => {c: '3', r: '1'}, 20002 => {c: '3', r: '2'}, 70002 => {c: '4', r: '2'}, 70003 => {c: '4', r: '3'}, 70004 => {c: '6', r: '3'}, 40002 => {c: '8', r: '3'}, 20003 => {c: '5', r: '3'}, 20004 => {c: '7', r: '3'}},
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised",
            data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
            flow: {1 => 20001, 20001 => {1 => 70001}, 70001 => 2},
            nodes: [
              {
              label: 'Ticket fields.requested items includes any sample employee on-boarding - azure ad ',
              wf_node: 20001,
              data: {any: [{evaluate_on: 'ticket', name: 'requested_catalog_items', parent_value: '', multilevel_key: 'Ticket fields', operator: 'includes_any', value: [catalog_items_id[service_items[:azure][:name]]], subconditions: {}}]}
              },
              {
              label: 'Get User Details',
              wf_node: 70001,
              data: {name: 'trigger_app', value: 'getUserByUsername', orch_configs: @configs, params: {'username' => "#{get_placeholder(data_ids[service_items[:azure][:name]], "employee_first_name")}.#{get_placeholder(data_ids[service_items[:azure][:name]], "employee_last_name")}@<Enter Azure Tenant Id here .>"}, app_name: 'azure_ad_-_orch', label_id: '1'},
              additional_config: {type: 2}
              }
            ]
          },
          {
            wf_node: 2,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, events: []},
            flow: {2 => 20002, 20002 => {1 => 70002}, 70002 => 3},
            additional_config: {visible: 0, type: 2},
            nodes: [
              {
              wf_node: 20002,
              label: 'User does not already exist?',
              data: {any: [{evaluate_on: '70001', name: 'meta.system_message', parent_type: 'orchestration', parent_value: '70001', multilevel_key: 'A1 - Get User Details', multilevel_label: 'A1.system_message', operator: 'contains', value: 'does not exist'}]}
              },
              {
              label: 'Create User',
              wf_node: 70002,
              data: {name: 'trigger_app', value: 'createUser', orch_configs: @configs, params: {'account_enabled' => 'true', 'display_name' => "#{get_placeholder(data_ids[service_items[:azure][:name]], 'employee_first_name')} #{get_placeholder(data_ids[service_items[:azure][:name]], 'employee_last_name')}", 'mail_alias_name' => "#{get_placeholder(data_ids[service_items[:azure][:name]], 'employee_first_name')}", 'password' => '<Enter your password here .>', 'force_password_change' => 'false', 'user_principal_name' => "#{get_placeholder(data_ids[service_items[:azure][:name]], 'employee_first_name')}.#{get_placeholder(data_ids[service_items[:azure][:name]], 'employee_last_name')}@<Enter your Azure Tenant Id here .>", 'given_name' => "#{get_placeholder(data_ids[service_items[:azure][:name]], 'employee_first_name')} #{get_placeholder(data_ids[service_items[:azure][:name]], 'employee_last_name')}", 'job_title' => "#{get_placeholder(data_ids[service_items[:azure][:name]], 'job_title')}"}, app_name: 'azure_ad_-_orch', label_id: '2'},
              additional_config: {type: 2}
              }
            ]
          },
          {
            wf_node: 3,
            label: 'Orchestration Listener',
            data: { performer: {'type' => '3'}, events: [] },
            flow: { 3 => 70003, 70003 => 4 },
            additional_config: {visible: 0, type: 2},
              nodes: [
                {
                  label: 'Get Group Details',
                  wf_node: 70003,
                  data: {name: 'trigger_app', value: 'lookupGroup', orch_configs: @configs, params: {'display_name' => "#{get_placeholder(data_ids[service_items[:azure][:name]], "employee_first_name")} #{get_placeholder(data_ids[service_items[:azure][:name]], "employee_last_name")}", 'job_title' => "#{get_placeholder(data_ids[service_items[:azure][:name]], "job_title")}"}, app_name: 'azure_ad_-_orch', label_id: '3'},
                  additional_config: {type: 2}
                }
            ]
          },
          {
            wf_node: 4,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, events: []},
            flow: {4 => 20003, 20003 => {1 => 70004}, 70004 => 5},
            additional_config: {visible: 0, type: 2},
            nodes: [
              {
                label: 'Add User to Group',
                wf_node: 70004,
                data: {name: 'trigger_app', value: 'addUserToGroup', orch_configs: @configs, params: {'username' => '{{A2.userPrincipalName}}', 'group_object_id' => '{{A3.id}}'}, app_name: 'azure_ad_-_orch', label_id: '4'},
                additional_config: {type: 2}
              },
              {
                label: 'Group Returned?',
                wf_node: 20003,
                data: {any: [{evaluate_on: '70003', name: 'id', parent_type: 'orchestration', parent_value: '70003', multilevel_key: 'A3 - Get Group Details', operator: 'is_not_empty'}]}
              }
            ]
          },
          {
            wf_node: 5,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, events: []}, flow: {5 => 20004, 20004 => {1 => 40002}},
            additional_config: {visible: 0, type: 2},
            nodes: [
              {
                label: 'Resolve Ticket/ Notify Requester',
                wf_node: 40002,
                data: {target: 'ticket', actions: [{name: 'status', value: '4'}, {name: 'send_email_to_requester', email_subject: 'Onboarding Request for {{A2.displayName}} complete', email_body: "<p style=''><span style='font-size: 14px;'>Successfully added </span><span style=''>{{A2.displayName}} to the group </span><span style=''>{{A3.displayName}}</span></p>\n"}]}
              },
              {
                label: 'A4.Status_Code is 2xx',
                wf_node: 20004,
                data: {any: [{evaluate_on: '70004', name: 'meta.status_code', parent_type: 'orchestration', parent_value: '70004', multilevel_key: 'A4 - Add User to Group', operator: 'greater_than_or_eql', value: '200'}, {evaluate_on: '70004', name: 'meta.status_code', parent_type: 'orchestration', parent_value: '70004', multilevel_key: 'A4 - Add User to Group', operator: 'less_than', value: '300'}]}
              }
            ]
          }
        ]

      }
      ],
      slack: [
        {
         name: "Sample Slack Notification for High Priority #{incident_name.capitalize}",
         description: "This is a sample workflow to demonstrate the use of the Orchestration apps to automate posting a message into a dedicated Slack Channel for high priority #{incident_name.pluralize}.",
         status: Workflow::STATES[:inactive],
         position: @wf_position + 1, module_id: 1,
         additional_config: {1 => {c: '1', r: '1'}, 70001 => {c: '3', r: '1'}, 40001 => {c: '5', r: '1'}, 20001 => {c: '2', r: '1'}, 20002 => {c: '4', r: '1'}},
         events: [
           {
             wf_node: 1,
             label: "#{incident_name.capitalize} is raised ", data: {performer: {'type' => '3'}, events: [{name: modified_event_name('incident'), value: 'create'}]},
             flow: {1 => 20001, 70001 => 2, 20001 => {1 => 70001}},
             nodes: [
               {
                 label: "Post Message to Major #{incident_name.capitalize.pluralize} Team",
                 wf_node: 70001,
                 data: {name: 'trigger_app', value: 'postAMessage', orch_configs: @configs, params: {'channel' => '<Enter your Channel ID here .>', 'text' => "<!channel> A high priority #{incident_name} has been raised on the service desk that needs your immediate attention :\n\n*Subject:* {{ticket.subject}}\n*Ticket URL:* {{ticket.url}}\n"}, app_name: 'slack_-_orch', label_id: '1'},
                 additional_config: {type: 2}
               },
               {
                 label: 'High Priority?',
                 wf_node: 20001,
                 data: {any: [{evaluate_on: 'ticket', name: 'urgency', parent_value: '', multilevel_key: 'Ticket Fields', operator: 'is', value: '3'}, {evaluate_on: 'ticket', name: 'impact', parent_value: '', multilevel_key: 'Ticket Fields', operator: 'is', value: '3'}]}
               }
             ]
           },
           {
             wf_node: 2,
             label: 'Orchestration Listener',
             data: {performer: {'type' => '3'}, events: []}, flow: {2 => 20002, 20002 => {1 => 40001}},
             additional_config: {visible: 0, type: 2},
             nodes: [
               {
                 label: 'Add note',
                 wf_node: 40001,
                 data: {target: 'ticket', actions: [{name: 'add_note', private_add_note: 'true', body_html_add_note0: "<p>High Priority #{incident_name.capitalize.pluralize} Team successfully notified via Slack</p>\n", private_add_note0: 'true', identity: 'add_note0'}]}
               },
               {
                 label: 'Success?',
                 wf_node: 20002,
                 data: {any: [{evaluate_on: '70001', name: 'meta.status_code', parent_type: 'orchestration', parent_value: '70001', multilevel_key: "A1 - Post Message to Major #{incident_name.capitalize.pluralize} Team", operator: 'is', value: '200'}]}
               }
             ]
           }
         ]
      }
      ],
      awslamda: [
        {
          name: 'Sample - How to invoke a Lambda function from the Workflow Automator', description: 'This is a sample workflow to demonstrate how to invoke a lambda function from the workflow automation using the AWS Lambda orchestration app.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {1 => {c: '1', r: '1'}, 20001 => {c:'2', r:'1'}, 20002 => { c:'4', r:'1' }, 40001 => { c:'5', r:'1' }, 70001 => {c:'3', r:'1'}},
          events:
          [
            {
              wf_node: 1,
              label: "#{sr_name.capitalize} is raised ",
              data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
              flow: { 1 => 20001 , 20001 => { 1 => 70001 } , 70001 => 2 },
              nodes: [
                {
                  label: 'AWS Lamda Request',
                  wf_node: 20001,
                  data: {any: [{evaluate_on:'ticket', name: 'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:awslamda][:name]]], subconditions:{}}]}
                },
                {
                  label: 'Invoke function',
                  wf_node: 70001,
                  data: { name: 'trigger_app', value: 'invokeFunction', orch_configs: @configs, params: {'region' => '{{ticket.ri_72_cf_region}}', 'function_name' => '<Enter name of the Lambda function here .>'} , app_name: 'aws_lambda_-_orch', label_id: '1', osr_config: {}},
                  additional_config: {type: 2}
                }
              ]
            },
            {
              wf_node: 2,
              label: 'Orchestration Listener',
              data: { performer: {'type' => '3'}, events: []},
              flow: {2 => 20002, 20002 => {1 => 40001}},
              additional_config: { visible: 0, type: 2 },
              nodes: [
                {
                  label: 'Function invoked successfully?',
                  wf_node: 20002,
                  data: {any: [{evaluate_on: '70001', name: 'meta.status_code', parent_type:'orchestration', parent_value: '70001', multilevel_key: 'A1 - Invoke function', multilevel_label: 'A1.meta.status_code', operator: 'greater_than_or_eql', value: '200'}, {evaluate_on: '70001', name: 'meta.status_code', parent_type: 'orchestration', parent_value: '70001', multilevel_key:'A1 - Invoke function', multilevel_label:'A1.meta.status_code', operator:'less_than', value:'300'}]}
                },
                {
                  label: 'Add success note',
                  wf_node: 40001,
                  data: {target:'ticket', actions:[{name:'add_note', body_html_add_note0:'<p style="">Function has been successfully executed.</p><p style="">Payload: {{A1.payload}}</p>\n', identity:'add_note0'}]}
                }
              ]

            }
          ]
        }
      ],
        gcalendar: [
          {
          name:'Sample - Create Google Calendar Event when Change is created' , description:'This is a sample workflow to demonstrate the use of the Google Calendar orchestration app to create an event in a shared calendar when a change is created.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 1, module_id: Workflow::WF_MODULES_LIST['change'],
          additional_config: {1 => {c: '1', r: '1'}, 20002 => {c:'2', r:'2'}, 40001 => {c:'2', r:'3'}, 40002 => {c:'3', r:'2'}, 70001 => {c:'2', r:'1'}},
          events: [
            {
              wf_node: 1,
              label:'Change is created',
              data: { events: [{name:'itil_action', value:'create'}]},
              flow: {1 => 70001, 70001 => 2},
              nodes: [
                {
                label: 'Create event',
                wf_node: 70001,
                data: { name:'trigger_app', value:'createEvent', orch_configs:@configs, params:{'calendar_id' => '<Enter your Change calendar ID here>', 'start_datetime' => '{{ change.planned_start_date | date: "%Y-%m-%dT%H:%M:%S" }}', 'end_datetime' => '{{ change.planned_end_date | date: "%Y-%m-%dT%H:%M:%S" }}', 'summary' => '{{change.subject}}', 'guests_can_invite_others':'true'}, app_name:'google_calendar_-_orch', label_id:'1', osr_config:{}},
                additional_config: {type: 2}
              }
            ]
            },
            {
              wf_node: 2,
              label: 'Orchestration Listener',
              data: { performer: {'type' => '3'}, events: []},
              flow: { 2 => 20002 , 20002 => { 0 => 40001 , 1 => 40002 }},
              additional_config: { visible: 0, type: 2 },
              nodes:[
              {
                label:'Event created?',
                wf_node: 20002,
                data: {any:[{evaluate_on:'70001', name:'meta.status_code', parent_type:'orchestration', parent_value:'70001', multilevel_key:'A1 - Create event', operator:'is', value:'200'}]}
              },
              {
                label:'Add Failure Note',
                wf_node:40001,
                data: {target:'change', 'actions':[{name:'add_note', body_html_add_note0:'<p>Failed to create event in Google Calendar.<span><br></span></p><p><br></p><p>Reason:</p><p>{{A1.meta.system_message}}<br></p>', public_add_note0:'true', public_add_note:'true', identity:'add_note0'}]}
              },
              {
                label:'Add Success Note',
                wf_node:40002,
                data: {target:'change', actions:[{'name':'add_note', body_html_add_note0:'<p>Successfully created an event in Google Calendar with ID {{A1.id}}.</p><p><br></p><p><br></p>\n', public_add_note0:'true', public_add_note:'true', identity:'add_note0'}]}
              }]
            }
          ]
        }
        ],
        microsoftad: [
          {
          name:'Sample - Employee Onboarding Microsoft Active Directory' , description:'This is a sample workflow to demonstrate the use of the Microsoft Active Directory orchestration app to onboard an employee.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {1 => {c: '1', r: '1'}, 20001 => {c:'2', r:'1'}, 20003 => {c:'3', r:'2'}, 20005 => {c:'4', r:'3'}, 20006 => {c:'6', r:'3'}, 40001 => {c:'7', r:'3'}, 70001 => {c:'3', r:'1'}, 70002 => {c:'4', r:'2'}, 70003 => {c:'5', r:'3'}},
          events: [
            {
              wf_node: 1,
              label: "#{sr_name.capitalize} is raised ",
              data: { performer: {'type' => '3'}, events: [{ name: modified_event_name('service_request'), value: 'create'}]},
              flow: {1 => 20001, 20001 => {1 => 70001}, 70001 => 2},
              nodes: [
              {
                label: 'Onboarding AD Request?',
                wf_node: 20001,
                data: {any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:microsoftad][:name]]], subconditions:{}}]},
              },
              {
                label: 'Get user details',
                wf_node: 70001,
                data: {name:'trigger_app', value:'getUserDetails', orch_configs:@configs, params:{name:'{{ticket.ri_49_cf_employee_first_name}}.{{ticket.ri_49_cf_employee_last_name}}'}, app_name:'microsoft_active_directory_-_orch', label_id:'1', osr_config:{name:'< Select OSR Configs .>'}},
                additional_config: { visible: 0, type: 2 },
              }
            ]
            },
            {
              wf_node: 2,
              label: 'Orchestration Listener',
              data: { performer: {'type' => '3'}, events: []},
              flow: {2 => 20003, 20003 => {1 => 70002}, 70002 => 3},
              additional_config: { visible: 0, type: 2 },
              nodes:[
              {
                label:'User does not already exist?',
                wf_node: 20003,
                data: {any:[{evaluate_on:'70001', name:'meta.system_message', parent_type:'orchestration', parent_value:'70001', multilevel_key:'A1 - Get user details', multilevel_label:'A1.meta.system_message', operator:'contains', value:'does not exist'}]}
              },
              {
                label:'Create user',
                wf_node:70002,
                data: {name:'trigger_app', value:'createUser', orch_configs: @configs, params:{name:'{{ticket.ri_49_cf_employee_first_name}}.{{ticket.ri_49_cf_employee_last_name}}', account_password:'<Enter your Account Password here .>', change_password_at_logon:'true', city:'{{ticket.ri_49_cf_location}}', enabled:'true', given_name:'{{ticket.ri_49_cf_employee_first_name}} {{ticket.ri_49_cf_employee_last_name}}', title:'{{ticket.ri_49_cf_job_title}}'}, app_name:'microsoft_active_directory_-_orch', label_id:'2', osr_config:{name:'<Enter your OSR Configs here .>'}},
                additional_config: { type: 2 }
              }]
            },
            {
              wf_node: 3,
              label: 'Orchestration Listener',
              data: { performer: {'type' => '3'}, events: []},
              flow: {3 => 20005, 20005 => {1 => 70003}, 70003 => 4},
              additional_config: { visible: 0, type: 2 },
              nodes:[
              {
                label:'Success?',
                wf_node: 20005,
                data:{any:[{evaluate_on:'70002', name:'meta.status_code', parent_type:'orchestration', parent_value:'70002', multilevel_key:'A2 - Create user', multilevel_label:'A2.meta.status_code', operator:'greater_than_or_eql', value:'200'}, {evaluate_on:'70002', name:'meta.status_code', parent_type:'orchestration', parent_value:'70002', multilevel_key:'A2 - Create user', multilevel_label:'A2.meta.status_code', operator:'less_than', value:'300'}]},
              },
              {
                label:'Add user(s) to multiple groups',
                wf_node: 70003,
                data: {name: 'trigger_app', value: 'addUserToMultipleGroups', orch_configs: @configs, params:{group_names:'{{ticket.ri_49_cf_department}}, {{ticket.ri_49_cf_location}}', members:'{{ticket.ri_49_cf_employee_first_name}}.{{ticket.ri_49_cf_employee_last_name}}'}, app_name:'microsoft_active_directory_-_orch', label_id:'3', osr_config:{name:'<Enter your OSR Configs here .>'}},
                additional_config: { visible: 0, type: 2 },
              }]
            },
            {
              wf_node: 4,
              label: 'Orchestration Listener',
              data: { performer: {'type' => '3'}, events: []},
              flow: { 4 => 20006,  20006 => { 1 => 40001}},
              additional_config: { visible: 0, type: 2 },
              nodes:[
              {
                label:'Success?',
                wf_node: 20006,
                data: {any:[{evaluate_on:'70003', name:'meta.status_code', parent_type:'orchestration', parent_value:'70003', multilevel_key:'A3 - Add user(s) to multiple groups', multilevel_label:'A3.meta.status_code', operator:'greater_than_or_eql', value:'200'}, {evaluate_on:'70003', name:'meta.status_code', parent_type:'orchestration', parent_value:'70003', multilevel_key:'A3 - Add user(s) to multiple groups', multilevel_label:'A3.meta.status_code', operator:'less_than', value:'300'}]}
              },
              {
                label:'Add note',
                wf_node: 40001,
                data: {target:'ticket', actions:[{name:'add_note', body_html_add_note0:'Successfully created user {{ticket.ri_49_cf_employee_first_name}} {{ticket.ri_49_cf_employee_last_name}} and added them to relevant groups. \n', identity:'add_note0'}]}
              }]
            }
          ]
        }
        ],
        zoom: [
          {
          name:'Sample - Zoom Pro User Provisioning Request' , description:'This is a sample workflow to demonstrate the use of the Zoom orchestration app to upgrade a user account from Basic to Pro in Zoom.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c:'5', r:'1'}, 40002 => {c:'3', r:'1'}, 70001 => {c:'4', r:'1'}},
          events: [
              { wf_node: 1,
                label: "#{sr_name.capitalize} is raised ",
                data: { performer: {'type' => '3'}, events: [{ name: modified_event_name('service_request'), value: 'create'}]},
                flow: {1 => 20001, 20001 => {1 => 40002}, 40002 => 3},
                nodes:[
                  {
                    label:'Zoom Request',
                    wf_node: 20001,
                    data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:zoom][:name]]], subconditions:{}}]}
                  },
                  {
                    label:'Send approval mail to reporting manager',
                    wf_node: 40002,
                    data:{ target:'ticket', actions:[{name:'send_approval_mail', value:'-3' }]},
                    additional_config: { type:1 }
                  }
                ]
              },
              {
                wf_node: 2,
                label:'Orchestration Listener',
                data: { performer: {'type' => '3'}, events: []},
                flow: {2 => 40001},
                additional_config: { visible: 0, type: 2 },
                nodes:[
                  {
                    label:'Set status as resolved',
                    wf_node: 40001,
                    data:{target:'ticket', actions:[{name:'status', value:'4'}, {name:'add_note', body_html_add_note1:'Successfully fulfilled request to upgrade from Zoom Basic to Zoom Pro license. \n', identity:'add_note1'}]},
                  }
                ]
              },
              { wf_node: 3,
                label:'Approval',
                data: {performer:{type:'3'}, events: [{name:'approval_status', from:'--', to:'--'}]},
                flow: {3 => {1 => 70001}, 70001 => 2},
                additional_config: { visible: 0, type: 1 },
                nodes:[
                  {
                    label:'Update user with email',
                    wf_node: 70001,
                    data:{name:'trigger_app', value:'updateUserWithEmail', orch_configs:@configs, params:{email:'{{ticket.actual_requester.email}}', type:'2'}, app_name:'zoom_-_orch', label_id:'1', osr_config:{}},
                    additional_config: { type:2 }
                  }
                ]
              }
          ]
        }
        ],
        msteams: [
          {
            name: "Sample - MS Teams Notification for High Priority #{incident_name.capitalize}" , description: "This is a sample workflow to demonstrate the use of the Orchestration apps to automate posting a message into a dedicated MS Teams Channel for high priority #{incident_name.pluralize}.",
            status: Workflow::STATES[:inactive],
            position: @wf_position + 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
            additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 70001 => {c:'3', r:'1'}, 20002 => {c:'4', r:'1'}, 40001 => {c:'5', r:'1'}},
            events: [
              {
                  wf_node: 1,
                  label: "#{incident_name.capitalize} is raised",
                  data: {performer:{'type' => '3'}, events: [{name: modified_event_name('incident'), value:'create'}]},
                  flow: {1 => 20001, 20001 => {1 => 70001}, 70001 => 2},
                  nodes: [
                    {
                        label:'High Priority?',
                        wf_node: 20001,
                        data: { all:[{evaluate_on:'ticket', name:'urgency', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Urgency', operator:'is', value:'3'}, {evaluate_on:'ticket', name:'impact', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Impact', operator:'is', value:'3'}]}
                    },
                    {
                        label: "Post Message for Major #{incident_name.capitalize.pluralize} to Team",
                        wf_node: 70001,
                        data: { name:'trigger_app', value:'postMessage', orch_configs:@configs, params:{channel_url:'<Enter your Channel URL here .>', text: "A high priority #{incident_name} has been raised on the service desk that needs your immediate attention :\n\n Subject: VPN service is down\n Ticket URL: <Enter your Ticket URL here .>"}, app_name:'ms_teams_-_orch', label_id:'1', osr_config:{}},
                        additional_config: { type:2 }
                    }
                  ]
              },
              {
                  wf_node: 2,
                  label:'Orchestration Listener',
                  data: {performer: {'type' => '3'}, events:[]},
                  flow: {2 => 20002, 20002 => { 1 => 40001}},
                  additional_config: {visible: 0, type: 2},
                  nodes: [
                    {
                      label:'Success?',
                      wf_node: 20002,
                      data: {any:[{evaluate_on:'70001', name:'meta.status_code', parent_type:'orchestration', parent_value:'70001', multilevel_key: "A1 - Post Message to Major #{incident_name.capitalize.pluralize} Team", operator:'is', value:'200'}]}
                  },
                  {
                      label:'Add note',
                      wf_node: 40001,
                      data: {target:'ticket', actions:[{name:'add_note', private_add_note:'true', body_html_add_note0: "High Priority #{incident_name.capitalize.pluralize} Team successfully notified via MS Teams .\n", private_add_note0:'true', identity:'add_note0'}]}
                  }
                ]
              }
            ]
        }
        ],
    azure_cloud: [
      {
        name:'Power on Azure VM' , description:'Sample workflow to demonstrate the use case to Power on an Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 1,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 50001 => {c: '4', r: '1'}, 70001 => {c: '5', r: '1'}, 20002 => {c: '5', r: '2'}, 40001 => {c: '6', r: '2'}, 40002 => {c: '5', r: '3'}},
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
            flow: {
              1 => 20001,
              20001 => {
                1 => 60001
              },
              60001 => 50001,
              50001 => 70001,
              70001 => 2
            },
            nodes: [
              {
                label: 'Power on Azure VM service item requested?',
                wf_node: 20001,
                data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:azure_cloud][0][:name]]], subconditions:{}}]}
              },
              {
                label: 'Read from Assets',
                wf_node: 60001,
                data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:azure_cloud][0][:name]], 'azure_vm_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
              },
              {
                label: 'Parse Asset Custom fields',
                wf_node: 50001,
                data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                       output_data: [
                         {
                           n: 'root',
                           t: 0,
                           p: '$',
                           id: 'null',
                           c: [
                             {
                               'n' => 'resource_uri_'"#{ci_type_id[:azure_vm]}",
                               't' => 0,
                               'p' => '$.resource_uri_'"#{ci_type_id[:azure_vm]}",
                               'id' => 1,
                               'c' => []
                             },
                             {
                               'n' => 'subscription_id_'"#{ci_type_id[:azure_vm]}",
                               't' => 0,
                               'p' => '$.subscription_id_'"#{ci_type_id[:azure_vm]}",
                               'id' => 2,
                               'c' => []
                             },
                             {
                               'n' => 'item_name_'"#{ci_type_id[:virtual_machine]}",
                               't' => 0,
                               'p' => '$.item_name_'"#{ci_type_id[:virtual_machine]}",
                               'id' => 3,
                               'c' => []
                             }
                           ]
                         }
                       ]}
              },
              {
                label: 'Start Instance',
                wf_node: 70001,
                data: {
                  name: 'trigger_app',
                  value: 'startInstance',
                  orch_configs: @configs,
                  params: {
                    'resource_group_name' => '{% assign resource_uri = {{P1.root.resource_uri_'"#{ci_type_id[:azure_vm]}"'}}%}{% assign arr = resource_uri | split: "/" %}{{arr[4]}}',
                    'subscription_id' => '{{P1.root.subscription_id_'"#{ci_type_id[:azure_vm]}"'}}',
                    'virtual_machine_name' => '{{P1.root.item_name_'"#{ci_type_id[:virtual_machine]}"'}}'
                  },

                  app_name: 'azure_cloud_-_orch',
                  label_id: '1',
                  osr_config: {}
                },
                additional_config: {type: 2}
              }
            ]
          },
          {
            wf_node: 2,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, "events": []},
            additional_config: { visible: 0, type: 2 },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40001,
                0 => 40002
              }
            },
            nodes: [
              {
                label: 'Started Instance?',
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Start instance',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'greater_than_or_eql',
                      value: '200'
                    },
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Start instance',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'less_than',
                      value: '300'
                    }
                  ]
                }
              },
              {
                label: 'Resolve Ticket/ Notify Requester',
                wf_node: 40001,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'status',
                      value: '4'
                    },
                    {
                      name: 'add_note',
                      body_html_add_note1: '<p><span>Successfully powered on Azure VM </span><span>'"#{get_placeholder(data_ids[service_items[:azure_cloud][0][:name]], 'azure_vm')}"'</span></p>',
                      identity: 'add_note1'
                    }
                  ]
                }
              },
              {
                label: 'Failed to Start Instance',
                wf_node: 40002,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'add_note',
                      private_add_note: 'true',
                      body_html_add_note0: '<p>Unable to Power On Azure VM</p><p>Reason : {{A1.meta.system_message}}<br></p>',
                      private_add_note0: 'true',
                      identity: 'add_note0'
                    }
                  ]
                }
              }

            ]
          }
        ]
      },
      {
        name:'Power off Azure VM' , description:'Sample workflow to demonstrate the use case to Power off an Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 2,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 50001 => {c: '4', r: '1'}, 70001 => {c: '5', r: '1'}, 20002 => {c: '5', r: '2'}, 40001 => {c: '6', r: '2'}, 40002 => {c: '5', r: '3'}},
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
            flow: {
              1 => 20001,
              20001 => {
                1 => 60001
              },
              60001 => 50001,
              50001 => 70001,
              70001 => 2
            },
            nodes: [
              {
                label: 'Power off Azure VM service item requested?',
                wf_node: 20001,
                data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:azure_cloud][1][:name]]], subconditions:{}}]}
              },
              {
                label: 'Read from Assets',
                wf_node: 60001,
                data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:azure_cloud][1][:name]], 'azure_vm_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
              },
              {
                label: 'Parse Asset Custom fields',
                wf_node: 50001,
                data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                       output_data: [
                         {
                           n: 'root',
                           t: 0,
                           p: '$',
                           id: 'null',
                           c: [
                             {
                               'n' => 'resource_uri_'"#{ci_type_id[:azure_vm]}",
                               't' => 0,
                               'p' => '$.resource_uri_'"#{ci_type_id[:azure_vm]}",
                               'id' => 1,
                               'c' => []
                             },
                             {
                               'n' => 'subscription_id_'"#{ci_type_id[:azure_vm]}",
                               't' => 0,
                               'p' => '$.subscription_id_'"#{ci_type_id[:azure_vm]}",
                               'id' => 2,
                               'c' => []
                             },
                             {
                               'n' => 'item_name_'"#{ci_type_id[:virtual_machine]}",
                               't' => 0,
                               'p' => '$.item_name_'"#{ci_type_id[:virtual_machine]}",
                               'id' => 3,
                               'c' => []
                             }
                           ]
                         }
                       ]}
              },
              {
                label: 'Power Off Instance',
                wf_node: 70001,
                data: {
                  name: 'trigger_app',
                  value: 'powerOffInstance',
                  orch_configs: @configs,
                  params: {
                    'resource_group_name' => '{% assign resource_uri = {{P1.root.resource_uri_'"#{ci_type_id[:azure_vm]}"'}}%}{% assign arr = resource_uri | split: "/" %}{{arr[4]}}',
                    'subscription_id' => '{{P1.root.subscription_id_'"#{ci_type_id[:azure_vm]}"'}}' ,
                    'virtual_machine_name' => '{{P1.root.item_name_'"#{ci_type_id[:virtual_machine]}"'}}'
                  },

                  app_name: 'azure_cloud_-_orch',
                  label_id: '1',
                  osr_config: {}
                },
                additional_config: {type: 2}
              }
            ]
          },
          {
            wf_node: 2,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, "events": []},
            additional_config: { visible: 0, type: 2 },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40001,
                0 => 40002
              }
            },
            nodes: [
              {
                label: 'Powered Off Instance?',
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Power Off instance',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'greater_than_or_eql',
                      value: '200'
                    },
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Power Off instance',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'less_than',
                      value: '300'
                    }
                  ]
                }
              },
              {
                label: 'Resolve Ticket/ Notify Requester',
                wf_node: 40001,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'status',
                      value: '4'
                    },
                    {
                      name: 'add_note',
                      body_html_add_note1: '<p><span>Successfully powered off Azure VM </span><span>'"#{get_placeholder(data_ids[service_items[:azure_cloud][1][:name]], 'azure_vm')}"'</span></p>',
                      identity: 'add_note1'
                    }
                  ]
                }
              },
              {
                label: 'Failed to Power Off Instance',
                wf_node: 40002,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'add_note',
                      private_add_note: 'true',
                      body_html_add_note0: '<p>Unable to Power Off Azure VM</p><p>Reason : {{A1.meta.system_message}}<br></p>',
                      private_add_note0: 'true',
                      identity: 'add_note0'
                    }
                  ]
                }
              }
            ]
          }
        ]
      },
      {
        name:'Decommission Azure VM' , description:'Sample workflow to demonstrate the use case to Decommission an Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 3,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'}, 50001 => {c: '5', r: '1'}, 70001 => {c: '6', r: '1'}, 20002 => {c: '6', r: '2'}, 40002 => {c: '7', r: '2'}, 40003 => {c: '6', r: '3'}, 40004 => {c: '4', r: '2'}},
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
            flow: {
              1 => 20001,
              20001 => {
                1 => 60001
              },
              60001 => 40001,
              40001 => 2
            },
            nodes: [
              {
                label: 'Decommission Azure VM service item requested?',
                wf_node: 20001,
                data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:azure_cloud][2][:name]]], subconditions:{}}]}
              },
              {
                label: 'Read from Assets',
                wf_node: 60001,
                data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:azure_cloud][2][:name]], 'azure_vm_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
              },
              {
                label: 'Send approval mail to r1.managed by',
                wf_node: 40001,
                data: {target: 'ticket', actions: [{name: 'send_approval_mail', value: 'agent_id', readers: [{'id' => 'R1', 'node_id' => 60001, 'value' => 'agent_id', 'name' => 'R1.Managed By', 'parent' => 'reader'}]}]},
                additional_config: {type: 1}
              }
            ]
          },
          {
            wf_node: 2,
            label: 'Send Approval',
            data: {performer: {type: '3'}, events: [{name: 'approval_status', from: '--', to: '--'}]},
            flow:{
              2 => {
                1 => 50001,
                2 => 40004
              },
              50001 => 70001,
              70001 => 3
            },
            additional_config: { visible: 0, type: 1 },
            nodes: [
              {
                label: 'Parse Asset Custom fields',
                wf_node: 50001,
                data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                       output_data: [
                         {
                           n: 'root',
                           t: 0,
                           p: '$',
                           id: 'null',
                           c: [
                             {
                               'n' => 'resource_uri_'"#{ci_type_id[:azure_vm]}",
                               't' => 0,
                               'p' => '$.resource_uri_'"#{ci_type_id[:azure_vm]}",
                               'id' => 1,
                               'c' => []
                             },
                             {
                               'n' => 'subscription_id_'"#{ci_type_id[:azure_vm]}",
                               't' => 0,
                               'p' => '$.subscription_id_'"#{ci_type_id[:azure_vm]}",
                               'id' => 2,
                               'c' => []
                             },
                             {
                               'n' => 'item_name_'"#{ci_type_id[:virtual_machine]}",
                               't' => 0,
                               'p' => '$.item_name_'"#{ci_type_id[:virtual_machine]}",
                               'id' => 3,
                               'c' => []
                             }
                           ]
                         }
                       ]}
              },
              {
                label: 'Delete Instance',
                wf_node: 70001,
                data: {
                  name: 'trigger_app',
                  value: 'deleteInstance',
                  orch_configs: @configs,
                  params: {
                    'resource_group_name' => '{% assign resource_uri = {{P1.root.resource_uri_'"#{ci_type_id[:azure_vm]}"'}}%}{% assign arr = resource_uri | split: "/" %}{{arr[4]}}',
                    'subscription_id' => '{{P1.root.subscription_id_'"#{ci_type_id[:azure_vm]}"'}}' ,
                    'virtual_machine_name' => '{{P1.root.item_name_'"#{ci_type_id[:virtual_machine]}"'}}'
                  },
                  app_name: 'azure_cloud_-_orch',
                  label_id: '1',
                  osr_config: {}
                },
                additional_config: {type: 2}
              },
              {
                label: 'Close ticket/ Notify Requester',
                wf_node: 40004,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'send_email_to_requester',
                      email_subject: 'Your Request {{ticket.id}} is rejected',
                      email_body: '<p>Hi {{ticket.requester.name}},</p><p><span >Your request {{ticket.id}} for {{ticket.service_request_item_names}} is rejected and will now be closed.</span</p>'
                    }
                  ]
                }
              }
            ]
          },
          {
            wf_node: 3,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, "events": []},
            additional_config: { visible: 0, type: 2 },
            flow: {
              3 => 20002,
              20002 => {
                1 => 40002,
                0 => 40003
              }
            },
            nodes: [
              {
                label: 'Deleted Instance?',
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Delete instance',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'greater_than_or_eql',
                      value: '200'
                    },
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Delete instance',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'less_than',
                      value: '300'
                    }
                  ]
                }
              },
              {
                label: 'Resolve Ticket/ Notify Requester',
                wf_node: 40002,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'status',
                      value: '4'
                    },
                    {
                      name: 'add_note',
                      body_html_add_note1: '<p><span>Successfully Decommissioned Azure VM </span><span>'"#{get_placeholder(data_ids[service_items[:azure_cloud][2][:name]], 'azure_vm')}"'</span></p>',
                      identity: 'add_note1'
                    }
                  ]
                }
              },
              {
                label: 'Failed to Delete Instance',
                wf_node: 40003,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'add_note',
                      private_add_note: 'true',
                      body_html_add_note0: '<p>Unable to Decommission Azure VM</p><p>Reason : {{A1.meta.system_message}}<br></p>',
                      private_add_note0: 'true',
                      identity: 'add_note0'
                    }
                  ]
                }
              }

            ]
          }
        ]
      },
      {
        name:'Resize Azure VM' , description:'Sample workflow to demonstrate the use case to Resize Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 4,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 50001 => {c: '4', r: '1'}, 70001 => {c: '5', r: '1'}, 20002 => {c: '5', r: '2'}, 40001 => {c: '6', r: '2'}, 40002 => {c: '5', r: '3'}},
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
            flow: {
              1 => 20001,
              20001 => {
                1 => 60001
              },
              60001 => 50001,
              50001 => 70001,
              70001 => 2
            },
            nodes: [
              {
                label: 'Resize Azure VM service item requested?',
                wf_node: 20001,
                data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:azure_cloud][3][:name]]], subconditions:{}}]}
              },
              {
                label: 'Read from Assets',
                wf_node: 60001,
                data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:azure_cloud][3][:name]], 'azure_vm_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
              },
              {
                label: 'Parse Asset Custom fields',
                wf_node: 50001,
                data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                       output_data: [
                         {
                           n: 'root',
                           t: 0,
                           p: '$',
                           id: 'null',
                           c: [
                             {
                               'n' => 'resource_uri_'"#{ci_type_id[:azure_vm]}",
                               't' => 0,
                               'p' => '$.resource_uri_'"#{ci_type_id[:azure_vm]}",
                               'id' => 1,
                               'c' => []
                             },
                             {
                               'n' => 'subscription_id_'"#{ci_type_id[:azure_vm]}",
                               't' => 0,
                               'p' => '$.subscription_id_'"#{ci_type_id[:azure_vm]}",
                               'id' => 2,
                               'c' => []
                             },
                             {
                               'n' => 'item_name_'"#{ci_type_id[:virtual_machine]}",
                               't' => 0,
                               'p' => '$.item_name_'"#{ci_type_id[:virtual_machine]}",
                               'id' => 3,
                               'c' => []
                             }
                           ]
                         }
                       ]}
              },
              {
                label: 'Resize VM size',
                wf_node: 70001,
                data: {
                  name: 'trigger_app',
                  value: 'resizeInstance',
                  orch_configs: @configs,
                  params: {
                    'resource_group_name' => '{% assign resource_uri = {{P1.root.resource_uri_'"#{ci_type_id[:azure_vm]}"'}}%}{% assign arr = resource_uri | split: "/" %}{{arr[4]}}',
                    'subscription_id' => '{{P1.root.subscription_id_'"#{ci_type_id[:azure_vm]}"'}}',
                    'virtual_machine_name' => '{{P1.root.item_name_'"#{ci_type_id[:virtual_machine]}"'}}',
                    'virtual_machine_size' => "#{get_placeholder(data_ids[service_items[:azure_cloud][3][:name]], '01_vm_size')}"
                  },
                  app_name: 'azure_cloud_-_orch',
                  label_id: '1',
                  osr_config: {}
                },
                additional_config: {type: 2}
              }
            ]
          },
          {
            wf_node: 2,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, "events": []},
            additional_config: { visible: 0, type: 2 },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40001,
                0 => 40002
              }
            },
            nodes: [
              {
                label: 'Resized VM?',
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Resize VM',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'greater_than_or_eql',
                      value: '200'
                    },
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Resize VM',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'less_than',
                      value: '300'
                    }
                  ]
                }
              },
              {
                label: 'Resolve Ticket/ Notify Requester',
                wf_node: 40001,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'status',
                      value: '4'
                    },
                    {
                      name: 'add_note',
                      body_html_add_note1: '<p><span>Successfully resized Azure VM </span><span>'"#{get_placeholder(data_ids[service_items[:azure_cloud][3][:name]], 'azure_vm')}"'</span></p>',
                      identity: 'add_note1'
                    }
                  ]
                }

              },
              {
                label: 'Failed to Resize VM',
                wf_node: 40002,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'add_note',
                      private_add_note: 'true',
                      body_html_add_note0: '<p>Unable to Resize VM</p><p>Reason : {{A1.meta.system_message}}</p>',
                      private_add_note0: 'true',
                      identity: 'add_note0'
                    }
                  ]
                }
              }
            ]
          }
        ]
      }
    ]
    }
      aws_cloud = [
        {
          name:'Power on AWS EC2 Instance' , description:'Sample workflow to demonstrate the use case to Power on AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 1,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 50001 => {c: '4', r: '1'}, 70001 => {c: '5', r: '1'}, 20002 => {c: '5', r: '2'}, 40001 => {c: '6', r: '2'}, 40002 => {c: '5', r: '3'}},
          events: [
            {
              wf_node: 1,
              label: "#{sr_name.capitalize} is raised ",
              data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
              flow: {
                1 => 20001,
                20001 => {
                  1 => 60001
                },
                60001 => 50001,
                50001 => 70001,
                70001 => 2
              },
              nodes: [
                {
                  label: 'Power on AWS EC2 Instance service item requested?',
                  wf_node: 20001,
                  data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:aws][0][:name]]], subconditions:{}}]}
                },
                {
                  label: 'Read from Assets',
                  wf_node: 60001,
                  data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:aws][0][:name]], 'ec2_instance_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
                },
                {
                  label: 'Parse Asset Custom fields',
                  wf_node: 50001,
                  data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                         output_data: [
                           {
                             n: 'root',
                             t: 0,
                             p: '$',
                             id: 'null',
                             c: [
                               {
                                 'n' => 'region_'"#{ci_type_id[:cloud]}",
                                 't' => 0,
                                 'p' => '$.region_'"#{ci_type_id[:cloud]}",
                                 'id' => 1,
                                 'c' => []
                               },
                               {
                                 'n' => 'cd_instance_id_'"#{ci_type_id[:aws_vm]}",
                                 't' => 0,
                                 'p' => '$.cd_instance_id_'"#{ci_type_id[:aws_vm]}",
                                 'id' => 2,
                                 'c' => []
                               }
                             ]
                           }
                         ]}
                },
                {
                  label: 'Start Instance',
                  wf_node: 70001,
                  data: {
                    name: 'trigger_app',
                    value: 'startInstance',
                    orch_configs: @configs,
                    params: {
                      'region' => '{{P1.root.region_'"#{ci_type_id[:cloud]}"'}}' ,
                      'instance_id' => '{{P1.root.cd_instance_id_'"#{ci_type_id[:aws_vm]}"'}}' },
                    app_name: 'aws_ec2_-_orch',
                    label_id: '1',
                    osr_config: {}
                  },
                  additional_config: {type: 2}
                }
              ]
            },
            {
              wf_node: 2,
              label: 'Orchestration Listener',
              data: {performer: {'type' => '3'}, "events": []},
              additional_config: { visible: 0, type: 2 },
              flow: {
                2 => 20002,
                20002 => {
                  1 => 40001,
                  0 => 40002
                }
              },
              nodes: [
                {
                  label: 'Started Instance?',
                  wf_node: 20002,
                  data: {
                    all: [
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Start instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'greater_than_or_eql',
                        value: '200'
                      },
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Start instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'less_than',
                        value: '300'
                      }
                    ]
                  }
                },
                {
                  label: 'Resolve Ticket/ Notify Requester',
                  wf_node: 40001,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'status',
                        value: '4'
                      },
                      {
                        name: 'add_note',
                        body_html_add_note1: '<p><span>Successfully powered on AWS EC2 Instance </span><span>'"#{get_placeholder(data_ids[service_items[:aws][0][:name]], 'ec2_instance_name')}"'</span></p>',
                        identity: 'add_note1'
                      }
                    ]
                  }

                },
                {
                  label: 'Failed to Start Instance',
                  wf_node: 40002,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'add_note',
                        private_add_note: 'true',
                        body_html_add_note0: '<p>Unable to Power On AWS EC2 Instance</p><p>Reason : {{A1.meta.system_message}}</p>',
                        private_add_note0: 'true',
                        identity: 'add_note0'
                      }
                    ]
                  }
                }
              ]
            }
          ]
        },
        {
          name:'Power off AWS EC2 Instance' , description:'Sample workflow to demonstrate the use case to Power off AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 2,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 50001 => {c: '4', r: '1'}, 70001 => {c: '5', r: '1'}, 20002 => {c: '5', r: '2'}, 40001 => {c: '6', r: '2'}, 40002 => {c: '5', r: '3'}},
          events: [
            {
              wf_node: 1,
              label: "#{sr_name.capitalize} is raised ",
              data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
              flow: {
                1 => 20001,
                20001 => {
                  1 => 60001
                },
                60001 => 50001,
                50001 => 70001,
                70001 => 2
              },
              nodes: [
                {
                  label: 'Power Off AWS EC2 Instance service item requested?',
                  wf_node: 20001,
                  data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:aws][1][:name]]], subconditions:{}}]}
                },
                {
                  label: 'Read from Assets',
                  wf_node: 60001,
                  data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:aws][1][:name]], 'ec2_instance_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
                },
                {
                  label: 'Parse Asset Custom fields',
                  wf_node: 50001,
                  data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                         output_data: [
                           {
                             n: 'root',
                             t: 0,
                             p: '$',
                             id: 'null',
                             c: [
                               {
                                 'n' => 'region_'"#{ci_type_id[:cloud]}",
                                 't' => 0,
                                 'p' => '$.region_'"#{ci_type_id[:cloud]}",
                                 'id' => 1,
                                 'c' => []
                               },
                               {
                                 'n' => 'cd_instance_id_'"#{ci_type_id[:aws_vm]}",
                                 't' => 0,
                                 'p' => '$.cd_instance_id_'"#{ci_type_id[:aws_vm]}",
                                 'id' => 2,
                                 'c' => []
                               }
                             ]
                           }
                         ]}
                },
                {
                  label: 'Stop Instance',
                  wf_node: 70001,
                  data: {
                    name: 'trigger_app',
                    value: 'stopInstance',
                    orch_configs: @configs,
                    params: {
                      'region' => '{{P1.root.region_'"#{ci_type_id[:cloud]}"'}}' ,
                      'instance_id' => '{{P1.root.cd_instance_id_'"#{ci_type_id[:aws_vm]}"'}}' },
                    app_name: 'aws_ec2_-_orch',
                    label_id: '1',
                    osr_config: {}
                  },
                  additional_config: {type: 2}
                }
              ]
            },
            {
              wf_node: 2,
              label: 'Orchestration Listener',
              data: {performer: {'type' => '3'}, "events": []},
              additional_config: { visible: 0, type: 2 },
              flow: {
                2 => 20002,
                20002 => {
                  1 => 40001,
                  0 => 40002
                }
              },
              nodes: [
                {
                  label: 'Stopped Instance?',
                  wf_node: 20002,
                  data: {
                    all: [
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Stop instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'greater_than_or_eql',
                        value: '200'
                      },
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Stop instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'less_than',
                        value: '300'
                      }
                    ]
                  }
                },
                {
                  label: 'Resolve Ticket/ Notify Requester',
                  wf_node: 40001,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'status',
                        value: '4'
                      },
                      {
                        name: 'add_note',
                        body_html_add_note1: '<p><span>Successfully powered off AWS EC2 Instance </span><span>'"#{get_placeholder(data_ids[service_items[:aws][1][:name]], 'ec2_instance_name')}"'</span></p>',
                        identity: 'add_note1'
                      }
                    ]
                  }
                },
                {
                  label: 'Failed to Stop Instance',
                  wf_node: 40002,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'add_note',
                        private_add_note: 'true',
                        body_html_add_note0: '<p>Unable to Power Off AWS EC2 Instance</p><p>Reason : {{A1.meta.system_message}}</p>',
                        private_add_note0: 'true',
                        identity: 'add_note0'
                      }
                    ]
                  }
                }

              ]
            }
          ]
        },
        {
          name:'Decommission AWS EC2 Instance' , description:'Sample workflow to demonstrate the use case to Decommission an AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 3,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'}, 50001 => {c: '5', r: '1'}, 70001 => {c: '6', r: '1'}, 20002 => {c: '6', r: '2'}, 40002 => {c: '7', r: '2'}, 40003 => {c: '6', r: '3'}, 40004 => {c: '4', r: '2'}},
          events: [
            {
              wf_node: 1,
              label: "#{sr_name.capitalize} is raised ",
              data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
              flow: {
                1 => 20001,
                20001 => {
                  1 => 60001
                },
                60001 => 40001,
                40001 => 2
              },
              nodes: [
                {
                  label: 'Decommission AWS EC2 Instance service item requested?',
                  wf_node: 20001,
                  data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:aws][2][:name]]], subconditions:{}}]}
                },
                {
                  label: 'Read from Assets',
                  wf_node: 60001,
                  data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:aws][2][:name]], 'ec2_instance_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
                },
                {
                  label: 'Send approval mail to r1.managed by',
                  wf_node: 40001,
                  data: {target: 'ticket', actions: [{name: 'send_approval_mail', value: 'agent_id', readers: [{'id' => 'R1', 'node_id' => 60001, 'value' => 'agent_id', 'name' => 'R1.Managed By', 'parent' => 'reader'}]}]},
                  additional_config: {type: 1}
                }
              ]
            },
            {
              wf_node: 2,
              label: 'Send Approval',
              data: {performer: {type: '3'}, events: [{name: 'approval_status', from: '--', to: '--'}]},
              flow:{
                2 => {
                  1 => 50001,
                  2 => 40004
                },
                50001 => 70001,
                70001 => 3
              },
              additional_config: { visible: 0, type: 1 },
              nodes: [
                {
                  label: 'Parse Asset Custom fields',
                  wf_node: 50001,
                  data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                         output_data: [
                           {
                             n: 'root',
                             t: 0,
                             p: '$',
                             id: 'null',
                             c: [
                               {
                                 'n' => 'region_'"#{ci_type_id[:cloud]}",
                                 't' => 0,
                                 'p' => '$.region_'"#{ci_type_id[:cloud]}",
                                 'id' => 1,
                                 'c' => []
                               },
                               {
                                 'n' => 'cd_instance_id_'"#{ci_type_id[:aws_vm]}",
                                 't' => 0,
                                 'p' => '$.cd_instance_id_'"#{ci_type_id[:aws_vm]}",
                                 'id' => 2,
                                 'c' => []
                               }
                             ]
                           }
                         ]}
                },
                {
                  label: 'Terminate Instance',
                  wf_node: 70001,
                  data: {
                    name: 'trigger_app',
                    value: 'terminateInstance',
                    orch_configs: @configs,
                    params: {
                      'region' => '{{P1.root.region_'"#{ci_type_id[:cloud]}"'}}',
                      'instance_id' => '{{P1.root.cd_instance_id_'"#{ci_type_id[:aws_vm]}"'}}' },
                    app_name: 'aws_ec2_-_orch',
                    label_id: '1',
                    osr_config: {}
                  },
                  additional_config: {type: 2}
                },
                {
                  label: 'Close ticket/ Notify Requester',
                  wf_node: 40004,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'send_email_to_requester',
                        email_subject: 'Your Request {{ticket.id}} is rejected',
                        email_body: '<p>Hi {{ticket.requester.name}},</p><p><span >Your request {{ticket.id}} for {{ticket.service_request_item_names}} is rejected and will now be closed.</span</p>'
                      }
                    ]
                  }
                }
              ]
            },
            {
              wf_node: 3,
              label: 'Orchestration Listener',
              data: {performer: {'type' => '3'}, "events": []},
              additional_config: { visible: 0, type: 2 },
              flow: {
                3 => 20002,
                20002 => {
                  1 => 40002,
                  0 => 40003
                }
              },
              nodes: [
                {
                  label: 'Terminated Instance?',
                  wf_node: 20002,
                  data: {
                    all: [
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Terminate instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'greater_than_or_eql',
                        value: '200'
                      },
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Terminate instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'less_than',
                        value: '300'
                      }
                    ]
                  }
                },
                {
                  label: 'Resolve Ticket/ Notify Requester',
                  wf_node: 40002,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'status',
                        value: '4'
                      },
                      {
                        name: 'add_note',
                        body_html_add_note1: '<p><span>Successfully Decommissioned AWS EC2 Instance </span><span>'"#{get_placeholder(data_ids[service_items[:aws][2][:name]], 'ec2_instance_name')}"'</span></p>',
                        identity: 'add_note1'
                      }
                    ]
                  }
                },
                {
                  label: 'Failed to Terminate Instance',
                  wf_node: 40003,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'add_note',
                        private_add_note: 'true',
                        body_html_add_note0: '<p>Unable to Decommission AWS EC2 Instance</p><p>Reason : {{A1.meta.system_message}}</p>',
                        private_add_note0: 'true',
                        identity: 'add_note0'
                      }
                    ]
                  }
                }

              ]
            }
          ]
        },
        {
          name:'Resize AWS EC2 Instance' , description:'Sample workflow to demonstrate the use case to Resize AWS EC2 Instance.AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 4,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 50001 => {c: '4', r: '1'}, 70001 => {c: '5', r: '1'}, 20002 => {c: '5', r: '2'}, 40001 => {c: '6', r: '2'}, 40002 => {c: '5', r: '3'}},
          events: [
            {
              wf_node: 1,
              label: "#{sr_name.capitalize} is raised ",
              data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
              flow: {
                1 => 20001,
                20001 => {
                  1 => 60001
                },
                60001 => 50001,
                50001 => 70001,
                70001 => 2
              },
              nodes: [
                {
                  label: 'Resize AWS EC2 Instance service item requested?',
                  wf_node: 20001,
                  data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:aws][3][:name]]], subconditions:{}}]}
                },
                {
                  label: 'Read from Assets',
                  wf_node: 60001,
                  data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:aws][3][:name]], 'ec2_instance_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
                },
                {
                  label: 'Parse Asset Custom fields',
                  wf_node: 50001,
                  data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                         output_data: [
                           {
                             n: 'root',
                             t: 0,
                             p: '$',
                             id: 'null',
                             c: [
                               {
                                 'n' => 'region_'"#{ci_type_id[:cloud]}",
                                 't' => 0,
                                 'p' => '$.region_'"#{ci_type_id[:cloud]}",
                                 'id' => 1,
                                 'c' => []
                               },
                               {
                                 'n' => 'cd_instance_id_'"#{ci_type_id[:aws_vm]}",
                                 't' => 0,
                                 'p' => '$.cd_instance_id_'"#{ci_type_id[:aws_vm]}",
                                 'id' => 2,
                                 'c' => []
                               }
                             ]
                           }
                         ]}
                },
                {
                  label: 'Modify Instace Type',
                  wf_node: 70001,
                  data: {
                    name: 'trigger_app',
                    value: 'modifyInstanceAttribute',
                    orch_configs: @configs,
                    params: {
                      'region' => '{{P1.root.region_'"#{ci_type_id[:cloud]}"'}}',
                      'instance_id' => '{{P1.root.cd_instance_id_'"#{ci_type_id[:aws_vm]}"'}}',
                      'instance_type' => "#{get_placeholder(data_ids[service_items[:aws][3][:name]], '01_instance_type')}"
                    },
                    app_name: 'aws_ec2_-_orch',
                    label_id: '1',
                    osr_config: {}
                  },
                  additional_config: {type: 2}
                }
              ]
            },
            {
              wf_node: 2,
              label: 'Orchestration Listener',
              data: {performer: {'type' => '3'}, "events": []},
              additional_config: { visible: 0, type: 2 },
              flow: {
                2 => 20002,
                20002 => {
                  1 => 40001,
                  0 => 40002
                }
              },
              nodes: [
                {
                  label: 'Resized Instance?',
                  wf_node: 20002,
                  data: {
                    all: [
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Resize instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'greater_than_or_eql',
                        value: '200'
                      },
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Resize instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'less_than',
                        value: '300'
                      }
                    ]
                  }
                },
                {
                  label: 'Resolve Ticket/ Notify Requester',
                  wf_node: 40001,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'status',
                        value: '4'
                      },
                      {
                        name: 'add_note',
                        body_html_add_note1: '<p><span>Successfully resized AWS EC2 Instance </span><span>'"#{get_placeholder(data_ids[service_items[:aws][3][:name]], 'ec2_instance_name')}"'</span></p>',
                        identity: 'add_note1'
                      }
                    ]
                  }

                },
                {
                  label: 'Failed to Resize Instance',
                  wf_node: 40002,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'add_note',
                        private_add_note: 'true',
                        body_html_add_note0: '<p>Unable to Resize Instance</p><p>Reason : {{A1.meta.system_message}}</p>',
                        private_add_note0: 'true',
                        identity: 'add_note0'
                      }
                    ]
                  }
                }
              ]
            }
          ]
        },
        {
          name:'Request a new AWS EC2 Instance' , description:'Sample workflow to demonstrate the use case to Request a new AWS EC2 Instance. AWS EC2 Instances are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app.',
          status: Workflow::STATES[:inactive],
          position: @wf_position + 5,
          module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 50001 => {c: '4', r: '1'}, 70001 => {c: '5', r: '1'}, 20002 => {c: '5', r: '2'}, 40001 => {c: '6', r: '2'}, 40002 => {c: '5', r: '3'}},
          events: [
            {
              wf_node: 1,
              label: "#{sr_name.capitalize} is raised ",
              data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
              flow: {
                1 => 20001,
                20001 => {
                  1 => 60001
                },
                60001 => 50001,
                50001 => 70001,
                70001 => 2
              },
              nodes: [
                {
                  label: 'Request a new AWS EC2 Instance service item?',
                  wf_node: 20001,
                  data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:aws][4][:name]]], subconditions:{}}]}
                },
                {
                  label: 'Read from Assets',
                  wf_node: 60001,
                  data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:aws][4][:name]], 'aws_image_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
                },
                {
                  label: 'Parse Asset Custom fields',
                  wf_node: 50001,
                  data: {source: '{{R1.custom_fields}}', title: 'Parse Asset Custom Fields', label_id: '1', json_payload:'',
                         output_data: [
                           {
                             n: 'root',
                             t: 0,
                             p: '$',
                             id: 'null',
                             c: [
                               {
                                 'n' => 'region_'"#{ci_type_id[:cloud]}",
                                 't' => 0,
                                 'p' => '$.region_'"#{ci_type_id[:cloud]}",
                                 'id' => 1,
                                 'c' => []
                               },
                               {
                                 'n' => 'item_id_'"#{ci_type_id[:image]}",
                                 't' => 0,
                                 'p' => '$.item_id_'"#{ci_type_id[:image]}",
                                 'id' => 2,
                                 'c' => []
                               }
                             ]
                           }
                         ]}
                },
                {
                  label: 'Run Instance',
                  wf_node: 70001,
                  data: {
                    name: 'trigger_app',
                    value: 'runInstance',
                    orch_configs: @configs,
                    params: {
                      'region' => '{{P1.root.region_'"#{ci_type_id[:cloud]}"'}}',
                      'image_id' => '{{P1.root.item_id_'"#{ci_type_id[:image]}"'}}',
                      'instance_type' => "#{get_placeholder(data_ids[service_items[:aws][4][:name]], '01_instance_type')}"
                    },
                    app_name: 'aws_ec2_-_orch',
                    label_id: '1',
                    osr_config: {}
                  },
                  additional_config: {type: 2}
                }
              ]
            },
            {
              wf_node: 2,
              label: 'Orchestration Listener',
              data: {performer: {'type' => '3'}, "events": []},
              additional_config: { visible: 0, type: 2 },
              flow: {
                2 => 20002,
                20002 => {
                  1 => 40001,
                  0 => 40002
                }
              },
              nodes: [
                {
                  label: 'Run Instance?',
                  wf_node: 20002,
                  data: {
                    all: [
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Run instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'greater_than_or_eql',
                        value: '200'
                      },
                      {
                        evaluate_on: '70001',
                        name: 'meta.status_code',
                        parent_type: 'orchestration',
                        parent_value: '70001',
                        multilevel_key: 'A1 - Run instance',
                        multilevel_label: 'A1.meta.status_code',
                        operator: 'less_than',
                        value: '300'
                      }
                    ]
                  }
                },
                {
                  label: 'Resolve Ticket/ Notify Requester',
                  wf_node: 40001,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'status',
                        value: '4'
                      },
                      {
                        name: 'add_note',
                        body_html_add_note1: '<p><span>Successfully launched new AWS EC2 Instance </span></p>',
                        identity: 'add_note1'
                      }
                    ]
                  }

                },
                {
                  label: 'Failed to Launch Instance',
                  wf_node: 40002,
                  data: {
                    target: 'ticket',
                    actions: [
                      {
                        name: 'add_note',
                        private_add_note: 'true',
                        body_html_add_note0: '<p>Unable to Launch new EC2 Instance</p><p>Reason : {{A1.meta.system_message}}</p>',
                        private_add_note0: 'true',
                        identity: 'add_note0'
                      }
                    ]
                  }
                }
              ]
            }
          ]
        }
      ]
      items[:aws] = aws_cloud
      items[:azure_cloud] << {
        name:'Request a new Azure VM' , description:'Sample workflow to demonstrate the use case to Request a new Azure VM. Azure VMs are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app.',
        status: Workflow::STATES[:inactive],
        position: @wf_position + 5,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 60001 => {c: '3', r: '1'}, 50001 => {c: '4', r: '1'}, 60002 => {c: '5', r: '1'}, 50002 => {c: '6', r: '1'}, 70001 => {c: '7', r: '1'}, 20002 => {c: '7', r: '2'}, 40001 => {c: '8', r: '2'}, 40002 => {c: '7', r: '3'}},
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {performer: {'type' => '3'}, events: [{name: modified_event_name('service_request'), value: 'create'}]},
            flow: {
              1 => 20001,
              20001 => {
                1 => 60001
              },
              60001 => 50001,
              50001 => 60002,
              60002 => 50002,
              50002 => 70001,
              70001 => 2
            },
            nodes: [
              {
                label: 'Request a new Azure VM service item?',
                wf_node: 20001,
                data:{any:[{evaluate_on:'ticket', name:'requested_catalog_items', parent_value:'', multilevel_key:'Ticket Fields', multilevel_label:'Ticket Fields.Requested items', operator:'includes_any', value:[catalog_items_id[service_items[:azure_cloud][4][:name]]], subconditions:{}}]}
              },
              {
                label: 'Read Azure Image Asset',
                wf_node: 60001,
                data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:azure_cloud][4][:name]], 'azure_image_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
              },
              {
                label: 'Parse Azure Image Asset',
                wf_node: 50001,
                data: {source: '{{R1.custom_fields}}', title: 'Parse Azure Image Asset', label_id: '1', json_payload:'',
                       output_data: [
                         {
                           n: 'root',
                           t: 0,
                           p: '$',
                           id: 'null',
                           c: [
                             {
                               'n' => 'region_'"#{ci_type_id[:cloud]}",
                               't' => 0,
                               'p' => '$.region_'"#{ci_type_id[:cloud]}",
                               'id' => 1,
                               'c' => []
                             },
                             {
                               'n' => 'resource_group_'"#{ci_type_id[:azure_image]}",
                               't' => 0,
                               'p' => '$.resource_group_'"#{ci_type_id[:azure_image]}",
                               'id' => 1,
                               'c' => []
                             },
                             {
                               'n' => 'subscription_id_'"#{ci_type_id[:azure_image]}",
                               't' => 0,
                               'p' => '$.subscription_id_'"#{ci_type_id[:azure_image]}",
                               'id' => 2,
                               'c' => []
                             },
                             {
                               'n' => 'image_source_'"#{ci_type_id[:image]}",
                               't' => 0,
                               'p' => '$.image_source_'"#{ci_type_id[:image]}",
                               'id' => 2,
                               'c' => []
                             }
                           ]
                         }
                       ]}
              },
              {
                label: 'Read Network Interface Asset',
                wf_node: 60002,
                data: {all: [{name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:azure_cloud][4][:name]], 'azure_network_interface_name_id')}"}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '2'}
              },
              {
                label: 'Parse Network Interface Asset',
                wf_node: 50002,
                data: {source: '{{R2.custom_fields}}', title: 'Parse Network Interface Asset', label_id: '2', json_payload:'',
                       output_data: [
                         {
                           n: 'root',
                           t: 0,
                           p: '$',
                           id: 'null',
                           c: [
                             {
                               'n' => 'resource_uri_'"#{ci_type_id[:azure_network_interface]}",
                               't' => 0,
                               'p' => '$.resource_uri_'"#{ci_type_id[:azure_network_interface]}",
                               'id' => 1,
                               'c' => []
                             }
                           ]
                         }
                       ]}
              },
              {
                label: 'Create Virtual Machine',
                wf_node: 70001,
                data: {
                  name: 'trigger_app',
                  value: 'createVirtualMachine',
                  orch_configs: @configs,
                  params: {
                    'resource_group_name' => '{{P1.root.resource_group_'"#{ci_type_id[:azure_image]}"'}}',
                    'subscription_id' => '{{P1.root.subscription_id_'"#{ci_type_id[:azure_image]}"'}}',
                    'virtual_machine_name' => "#{get_placeholder(data_ids[service_items[:azure_cloud][4][:name]], 'virtual_machine_name')}",
                    'resource_location' => '{{P1.root.region_'"#{ci_type_id[:cloud]}"'}}',
                    'admin_username' => "#{get_placeholder(data_ids[service_items[:azure_cloud][4][:name]], 'admin_username')}",
                    'admin_password' => "#{get_placeholder(data_ids[service_items[:azure_cloud][4][:name]], 'admin_password')}",
                    'computer_name' => "#{get_placeholder(data_ids[service_items[:azure_cloud][4][:name]], 'computer_name')}",
                    'network_interface_resource_id' => '{{P2.root.resource_uri_'"#{ci_type_id[:azure_network_interface]}"'}}',
                    'vm_size' => "#{get_placeholder(data_ids[service_items[:azure_cloud][4][:name]], '05_vm_size')}",
                    'os_disk_create_option' => 'FromImage',
                    'storage_reference_image_id' => '{{P1.root.image_source_'"#{ci_type_id[:image]}"'}}'
                  },
                  app_name: 'azure_cloud_-_orch',
                  label_id: '1',
                  osr_config: {}
                },
                additional_config: {type: 2}
              }
            ]
          },
          {
            wf_node: 2,
            label: 'Orchestration Listener',
            data: {performer: {'type' => '3'}, "events": []},
            additional_config: { visible: 0, type: 2 },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40001,
                0 => 40002
              }
            },
            nodes: [
              {
                label: 'Launched VM?',
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Create VM',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'greater_than_or_eql',
                      value: '200'
                    },
                    {
                      evaluate_on: '70001',
                      name: 'meta.status_code',
                      parent_type: 'orchestration',
                      parent_value: '70001',
                      multilevel_key: 'A1 - Create VM',
                      multilevel_label: 'A1.meta.status_code',
                      operator: 'less_than',
                      value: '300'
                    }
                  ]
                }
              },
              {
                label: 'Resolve Ticket/ Notify Requester',
                wf_node: 40001,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'status',
                      value: '4'
                    },
                    {
                      name: 'add_note',
                      body_html_add_note1: '<p><span>Successfully launched Azure VM </span><span>'"#{get_placeholder(data_ids[service_items[:azure_cloud][3][:name]], 'azure_vm')}"'</span></p>',
                      identity: 'add_note1'
                    }
                  ]
                }

              },
              {
                label: 'Failed to Launch VM',
                wf_node: 40002,
                data: {
                  target: 'ticket',
                  actions: [
                    {
                      name: 'add_note',
                      private_add_note: 'true',
                      body_html_add_note0: '<p>Unable to launch VM</p><p>Reason : {{A1.meta.system_message}}</p>',
                      private_add_note0: 'true',
                      identity: 'add_note0'
                    }
                  ]
                }
              }
            ]
          }
        ]
      }
      items[:azure_cloud] << { name: 'Delete Azure Disk', description: 'Sample workflow to demonstrate the use case to delete an Azure disk. Azure disks are discovered and synced to the Freshservice CMDB via the Azure Cloud Discovery app',
                               status: Workflow::STATES[:active],
                               position: @wf_position + 6,
                               module_id: Workflow::WF_MODULES_LIST['ticket'],
                               additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 60001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' }, 40002 => { c: '4', r: '2' }, 50001 => { c: '5', r: '1' }, 70001 => { c: '6', r: '1' }, 20002 => { c: '6', r: '2' }, 40003 => { c: '7', r: '2' }, 40004 => { c: '6', r: '3' } },
                               events: [
                                 { wf_node: 1,
                                   label: 'Service request is raised',
                                   data: { performer: { 'type' => '3' }, events: [{ name: 'service_request', value: 'create' }] },
                                   flow: { 1 => 20001, 20001 => { 1 => 60001 }, 60001 => 40001, 40001 => 2 },
                                   additional_config: nil,
                                   nodes: [
                                     { label: 'Delete Azure Disk service item requested?',
                                       wf_node: 20001,
                                       data: { any: [{ evaluate_on: 'ticket', name: 'requested_catalog_items', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Requested items', operator: 'includes_any', value: [catalog_items_id[service_items[:azure_cloud][5][:name]]], subconditions: {} }] }
                                     },
                                     { label: 'Read from assets',
                                       wf_node: 60001,
                                       data: { all: [{ name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:azure_cloud][5][:name]], 'azure_disk_name_id')}" }], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1' } },
                                     { label: 'Send approval mail to r1.managed by',
                                       wf_node: 40001,
                                       data: { target: 'ticket', actions: [{ name: 'send_approval_mail', value: 'agent_id', readers: [{ 'id' => 'R1', 'node_id' => 60001, 'value' => 'agent_id', 'name' => 'R1.Managed By', 'parent' => 'reader' }] }] },
                                       additional_config: { type: 1 }
                                     }] },
                                 { wf_node: 2,
                                   label: 'Send Approval',
                                   data: { performer: { type: '3' }, events: [{ name: 'approval_status', from: '--', to: '--' }] },
                                   flow: { 2 => { 1 => 50001, 2 => 40002 }, 50001 => 70001, 70001 => 3 },
                                   additional_config: { visible: 0, type: 1 },
                                   nodes: [
                                     { label: 'Close ticket/ Notify Requester',
                                       wf_node: 40002,
                                       data: { target: 'ticket', actions: [{ name: 'send_email_to_requester', email_subject: 'Your Request {{ticket.id}} is rejected', email_body: "<p style=\"\">Hi {{ticket.requester.name}},</p><p></p><p style=\"\"><span style=\"font-size: 14px;\">Your request {{ticket.id}} for {{ticket.service_request_item_names}} is rejected and will now be closed.</span></p>\n" }] }
                                     },
                                     { label: 'Parse Asset Custom fields',
                                       wf_node: 50001,
                                       data: { source: "{{R1.custom_fields}}", json_payload: '',
                                               title: 'Parse Asset Custom fields',
                                               output_data:
                                                 [{ n: 'root',
                                                    t: 0,
                                                    p: '$',
                                                    id: nil,
                                                    c: [
                                                      { n: "item_name_#{ci_type_id[:volume]}",
                                                        t: 0,
                                                        p: "$.item_name_#{ci_type_id[:volume]}",
                                                        id: 0,
                                                        c: [] },
                                                      { n: "resource_uri_#{ci_type_id[:azure_disk]}",
                                                        t: 0,
                                                        p: "$.resource_uri_#{ci_type_id[:azure_disk]}",
                                                        id: 1,
                                                        c: [] },
                                                      { n: "subscription_id_#{ci_type_id[:azure_disk]}",
                                                        t: 0,
                                                        p: "$.subscription_id_#{ci_type_id[:azure_disk]}",
                                                        id: 2,
                                                        c: [] }
                                                    ] }],
                                               label_id: '1' } },
                                     { label: 'Delete disk',
                                       wf_node: 70001,
                                       additional_config: { type: 2 },
                                       data:
                                         { name: 'trigger_app',
                                           value: 'deleteDisk',
                                           orch_configs: @configs,
                                           params: { resource_group_name: "{% assign resource_uri = {{{{P1.root.resource_uri_#{ci_type_id[:azure_disk]}}}}}%}{% assign arr = resource_uri | split: \"/\" %}{{arr[4]}}", subscription_id: "{{P1.root.subscription_id_#{ci_type_id[:azure_disk]}}}", disk_name: "{{P1.root.item_name_#{ci_type_id[:volume]}}}" }, app_name: 'azure_cloud_-_orch', label_id: '1', osr_config: {} } }]
                                 },
                                 { wf_node: 3,
                                   label: 'Orchestration Listener',
                                   data: { performer: { type: '3' }, events: [] },
                                   flow: { 3 => 20002, 20002 => { 1 => 40003, 0 => 40004 } },
                                   additional_config: { visible: 0, type: 2 },
                                   nodes: [{ label: 'Deleted Disk?',
                                             wf_node: 20002,
                                             data: { all:
                                                       [{ evaluate_on: '70001',
                                                          name: 'meta.status_code',
                                                          parent_type: 'orchestration',
                                                          parent_value: '70001',
                                                          multilevel_key: 'A1 - Delete disk',
                                                          multilevel_label: 'A1.meta.status_code',
                                                          operator: 'greater_than',
                                                          value: '199' },
                                                        { evaluate_on: '70001',
                                                          name: 'meta.status_code',
                                                          parent_type: 'orchestration',
                                                          parent_value: '70001',
                                                          multilevel_key: 'A1 - Delete disk',
                                                          multilevel_label: 'A1.meta.status_code',
                                                          operator: 'less_than',
                                                          value: '204' }] } },
                                           { label: 'Resolve Ticket/ Notify Requester',
                                             wf_node: 40003,
                                             data: { target: 'ticket', actions: [{ name: 'status', value: '4' }, { name: 'add_note', body_html_add_note1: "<p><span>Successfully deleted Azure disk </span><span>#{get_placeholder(data_ids[service_items[:azure_cloud][5][:name]], 'azure_disk_name')}</span></p>", identity: 'add_note1' }] } },
                                           { label: 'Failed to delete Azure disk',
                                             wf_node: 40004,
                                             data: { target: 'ticket', actions:
                                               [{ name: 'add_note',
                                                  private_add_note: 'true',
                                                  body_html_add_note0: "<p style=\"\">Unable to delete Azure disk</p><p style=\"\">Reason : {{A1.meta.system_message}}</p><p style=\"margin-bottom:15px;\"><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                                                  private_add_note0: 'true',
                                                  identity: 'add_note0' }] } }] }] }
      items[:aws] << { name: 'Delete AWS Disk', description: 'Sample workflow to demonstrate the use case to delete an AWS disk. AWS disks are discovered and synced to the Freshservice CMDB via the AWS Cloud Discovery app',
                       status: Workflow::STATES[:active],
                       position: @wf_position + 6,
                       module_id: Workflow::WF_MODULES_LIST['ticket'],
                       additional_config: { 1 => { c: "1", r: "1" }, 20001 => { c: "2", r: "1" }, 60001 => { c: "3", r: "1" }, 40001 => { c: "4", r: "1" }, 40002 => { c: "4", r: "2" }, 50001 => { c: "5", r: "1" }, 70001 => { c: "6", r: "1" }, 20002 => { c: "6", r: "2" }, 40003 => { c: "7", r: "2" }, 40004 => { c: "6", r: "3" } },
                       events: [
                         { wf_node: 1,
                           label: 'Service request is raised',
                           data: { performer: { 'type' => '3' }, events: [{ name: 'service_request', value: 'create' }] },
                           flow: { 1 => 20001, 20001 => { 1 => 60001 }, 60001 => 40001, 40001 => 2 },
                           additional_config: nil,
                           nodes: [
                             { label: 'Delete AWS Disk service item requested?',
                               wf_node: 20001,
                               data: { any: [{ evaluate_on: 'ticket', name: 'requested_catalog_items', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Requested items', operator: 'includes_any', value: [catalog_items_id[service_items[:aws][5][:name]]], subconditions: {} }] }
                             },
                             { label: 'Read from assets',
                               wf_node: 60001,
                               data: { all: [{ name: 'display_id', operator: 'is', value: "#{get_placeholder(data_ids[service_items[:aws][5][:name]], 'aws_disk_name_id')}" }], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1' } },
                             { label: 'Send approval mail to r1.managed by',
                               wf_node: 40001,
                               data: { target: 'ticket', actions: [{ name: 'send_approval_mail', value: 'agent_id', readers: [{ 'id' => 'R1', 'node_id' => 60001, 'value' => 'agent_id', 'name' => 'R1.Managed By', 'parent' => 'reader' }] }] },
                               additional_config: { type: 1 }
                             }] },
                         { wf_node: 2,
                           label: 'Send Approval',
                           data: { performer: { type: '3' }, events: [{ name: 'approval_status', from: '--', to: '--' }] },
                           flow: { 2 => { 1 => 50001, 2 => 40002 }, 50001 => 70001, 70001 => 3 },
                           additional_config: { visible: 0, type: 1 },
                           nodes: [
                             { label: 'Close ticket/ Notify Requester',
                               wf_node: 40002,
                               data: { target: 'ticket', actions: [{ name: 'send_email_to_requester', email_subject: 'Your Request {{ticket.id}} is rejected', email_body: "<p style=\"\">Hi {{ticket.requester.name}},</p><p></p><p style=\"\"><span style=\"font-size: 14px;\">Your request {{ticket.id}} for {{ticket.service_request_item_names}} is rejected and will now be closed.</span></p>\n" }] }
                             },
                             { label: 'Parse Asset Custom fields',
                               wf_node: 50001,
                               data: { source: "{{R1.custom_fields}}", json_payload: '',
                                       title: 'Parse Asset Custom fields',
                                       output_data:
                                         [{ n: 'root',
                                            t: 0,
                                            p: '$',
                                            id: nil,
                                            c: [
                                              { n: "region_#{ci_type_id[:cloud]}",
                                                t: 0,
                                                p: "$.region_#{ci_type_id[:cloud]}",
                                                id: 0,
                                                c: [] },
                                              { n: "item_id_#{ci_type_id[:volume]}",
                                                t: 0,
                                                p: "$.item_id_#{ci_type_id[:volume]}",
                                                id: 1,
                                                c: [] }
                                            ] }],
                                       label_id: '1' } },
                             { label: 'Delete disk',
                               wf_node: 70001,
                               additional_config: { type: 2 },
                               data:
                                 { name: 'trigger_app',
                                   value: 'deleteVolume',
                                   orch_configs: @configs,
                                   params: { volume_id: "{{P1.root.item_id_#{ci_type_id[:volume]}}}", region: "{{P1.root.region_#{ci_type_id[:cloud]}}}" }, app_name: 'aws_ec2_-_orch', label_id: '1', osr_config: {} } }]
                         },
                         { wf_node: 3,
                           label: 'Orchestration Listener',
                           data: { performer: { type: '3' }, events: [] },
                           flow: { 3 => 20002, 20002 => { 0 => 40004, 1 => 40003 } },
                           additional_config: { visible: 0, type: 2 },
                           nodes: [{ label: 'Deleted Disk?',
                                     wf_node: 20002,
                                     data: { all:
                                               [{ evaluate_on: '70001',
                                                  name: 'meta.status_code',
                                                  parent_type: 'orchestration',
                                                  parent_value: '70001',
                                                  multilevel_key: 'A1 - Delete volume',
                                                  multilevel_label: 'A1.meta.status_code',
                                                  operator: 'greater_than_or_eql',
                                                  value: '200' },
                                                { evaluate_on: '70001',
                                                  name: 'meta.status_code',
                                                  parent_type: 'orchestration',
                                                  parent_value: '70001',
                                                  multilevel_key: 'A1 - Delete volume',
                                                  multilevel_label: 'A1.meta.status_code',
                                                  operator: 'less_than_or_eql',
                                                  value: '299' }] }, additional_config: nil },
                                   { label: 'Resolve Ticket/ Notify Requester',
                                     wf_node: 40003,
                                     data: { target: 'ticket', actions: [{ name: 'status', value: '4' }, { name: 'add_note', body_html_add_note1: "<p><span>Successfully deleted AWS disk </span><span>#{get_placeholder(data_ids[service_items[:aws][5][:name]], 'aws_disk_name')}</span></p>", identity: 'add_note1' }] } },
                                   { label: 'Failed to delete AWS disk',
                                     wf_node: 40004,
                                     data: { target: 'ticket', actions:
                                       [{ name: 'add_note',
                                          private_add_note: 'true',
                                          body_html_add_note0: "<p style=\"\">Unable to delete AWS disk</p><p style=\"\">Reason : {{A1.meta.system_message}}</p><p style=\"margin-bottom:15px;\"><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                                          private_add_note0: 'true',
                                          identity: 'add_note0' }] } }] }] }

    items[:aws_discovery] = [
      {
        name: "Stop Instance - AWS",
        description: "Workflow for Stopping Instance in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 1,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
          1 => { c: "1", r: "1" },
          20001 => { c: "2", r: "1" },
          20002 => { c: "7", r: "1" },
          20004 => { c: "11", r: "1" },
          20005 => { c: "3", r: "1" },
          40003 => { c: "8", r: "1" },
          40009 => { c: "7", r: "2" },
          40010 => { c: "12", r: "1" },
          40011 => { c: "3", r: "2" },
          40012 => { c: "11", r: "2" },
          50002 => { c: "5", r: "1" },
          60003 => { c: "4", r: "1" },
          70002 => { c: "6", r: "1" },
          70003 => { c: "10", r: "1" },
          80001 => { c: "9", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][0][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:virtual_machine]}" => "i-03f8ea916d06f8c21"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 2,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:virtual_machine]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:virtual_machine]}",
                          id: 6,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Stop instance",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "stopInstance",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}",
                    instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any stop instance - aws",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][0][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][0][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][0][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: { type: "3" },
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                0 => 40009,
                1 => 40003
              },
              40003 => 80001,
              80001 => 3
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
              {
                label: "Action successful note",
                wf_node: 40003,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Successfully initiated the action to stop instance '{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'</p>",
                      identity: "add_note0"
                    }
                  ]
                }
              },
              {
                label: "Instance stopped?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Stop instance",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Stop instance",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
              },
              {
                label: "Action failure note",
                wf_node: 40009,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p style=\"\">Failed to stop the instance '{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              },
              {
                label: "Await instance status update",
                wf_node: 80001,
                data: {
                  based_on: { value: "1" },
                  title: "Await instance status update",
                  evaluate_on: "ticket",
                  name: "time_node",
                  time: { value: 60, format: "1" },
                  label_id: "1"
                },
                additional_config: {
                  type: 4
                }
              }
            ]
          },
          {
            wf_node: 3,
            label: "Timer Node",
            data: {
              performer: {
                type: "3"
              },
              events: [
                {
                  name: "ticket_action",
                  value: "schedule"
                }
              ]
            },
            flow: {
              3 => 70003,
              70003 => 4
            },
            additional_config: {
              visible: 0,
              type: 4
            },
            nodes: [
              {
                label: "Describe instance status",
                wf_node: 70003,
                data: {
                  name: "trigger_app",
                  value: "describeInstanceStatus",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "3",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              }
            ]
          },
          {
            wf_node: 4,
            label: "Orchestration Listener",
            data: {
              performer: { type: "3" },
              events: []
            },
            flow: {
              4 => 20004,
              20004 => {
                0 => 40012,
              1 => 40010
            }
          },
            additional_config: {
            visible: 0,
            type: 2
          },
            nodes: [
            {
              label: "Instance stopped?",
              wf_node: 20004,
              data: {
                any: [
                  {
                    evaluate_on: "70003",
                    name: "meta.system_message",
                    parent_type: "orchestration",
                    parent_value: "70003",
                    multilevel_key: "A3 - Describe instance status",
                    multilevel_label: "A3.meta.system_message",
                    operator: "contains",
                    value: "make sure instance is in running state"
                  }
                ]
              }
            },
            {
              label: "Set status as resolved ",
              wf_node: 40010,
              data: {
                target: "ticket",
                actions: [
                  {
                    name: "status",
                    value: "4"
                  },
                  {
                    name: "add_note",
                    body_html_add_note1: "<p>Instance has been successfully stopped.</p>\n",
                    identity: "add_note1"
                  }
                ]
              }
            },
            {
              label: "Failure note",
              wf_node: 40012,
              data: {
                target: "ticket",
                actions: [
                  {
                    name: "add_note",
                    body_html_add_note0: "<p>Failed to verify if the instance status has stopped.</p><p><br></p><p>Details</p><p>Code: {{A3.meta.status_code}}</p><p>Message: {{A3.meta.system_message}}</p><p>Status: {{A3.instance-state.name}}</p>",
                    identity: "add_note0"
                  }
                ]
              }
            }
          ]
          }
        ]
      },
      {
        name: "Start Instance - AWS",
        description: "Workflow for Starting Instance in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 2,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" },
                70003 => { c: "10", r: "1" },
                80001 => { c: "9", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: {
                type: "3"
              },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][1][:name]], 'asset_id')}"
                    }
                  ],
                        evaluate_on: "asset_fields",
                        order_by: "DESC",
                        sort_by: "updated_at",
                        evaluate_type: "assets",
                        label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                        json_payload: {
                          "region_#{ci_type_id[:cloud]}" => "us-west-2",
                          "item_id_#{ci_type_id[:virtual_machine]}" => "i-03f8ea916d06f8c21"
                        },
                      title: "Parse CI Fields",
                        output_data: [
                          {
                            n: "root",
                            t: 0,
                            p: "$",
                            id: nil,
                            c: [
                              {
                                n: "region_#{ci_type_id[:cloud]}",
                                t: 0,
                                p: "$.region_#{ci_type_id[:cloud]}",
                                id: 2,
                                c: []
                              },
                              {
                                n: "item_id_#{ci_type_id[:virtual_machine]}",
                                t: 0,
                                p: "$.item_id_#{ci_type_id[:virtual_machine]}",
                                id: 6,
                                c: []
                              }
                            ]
                          }
                        ],
                        label_id: "2"
                }
              },
              {
                label: "Start instance",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "startInstance",
                        orch_config_type: 2,
                        orch_configs: "{{R3.source_account_id}}",
                        params: {
                          region: "{{P2.root.region_#{ci_type_id[:cloud]}}}",
                          instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}"
                        },
                        app_name: "aws_cloud_discovery",
                        label_id: "2",
                        osr_config: {}
                    },
                      additional_config: {
                        type: 2
                      }
              },
              {
                label: "Ticket fields.requested items includes any start instance - aws ",
                      wf_node: 20001,
                      data: {
                        any: [
                          {
                            evaluate_on: "ticket",
                            name: "requested_catalog_items",
                            parent_value: "",
                            multilevel_key: "Ticket Fields",
                            multilevel_label: "Ticket Fields.Requested items",
                            operator: "includes_any",
                            value: [catalog_items_id[service_items[:aws_discovery][1][:name]]],
                            subconditions: {}
                          }
                        ]
                      }
                  },
                  {
                    label: "Check mandatory inputs",
                          wf_node: 20005,
                          data: {
                            all: [
                              {
                                evaluate_on: "ticket",
                                name: "requested_catalog_items",
                                parent_value: "",
                                multilevel_key: "Ticket Fields",
                                multilevel_label: "Ticket Fields.Requested items",
                                operator: "includes_any",
                                value: [catalog_items_id[service_items[:aws_discovery][1][:name]]],
                                subconditions: {
                                  "#{catalog_items_id[service_items[:aws_discovery][1][:name]]}" => [
                                    {
                                      name: "cf_asset_#{Account.current.id}",
                                      operator: "is_not_empty",
                                      field_type: "custom_lookup_bigint",
                                      getter: "lookup_field",
                                      data_source: "assets"
                                    }
                                  ]
                                }
                              }
                            ]
                      }
                    },
                    {
                      label: "Mandatory input absent note",
                      wf_node: 40011,
                      data: {
                        target: "ticket",
                        actions: [
                          {
                            name: "add_note",
                            body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                            identity: "add_note0"
                          }
                        ]
                      }
                    }
                ]
              },
              {
                  wf_node: 2,
                  label: "Orchestration Listener",
                  data: {
                    performer: { type: "3" },
                    events: []
                  },
                flow: {
                    2 => 20002,
                    20002 => {
                      0 => 40009,
                      1 => 40003
                    },
                    40003 => 80001,
                    80001 => 3
                  },
                  additional_config: {
                    visible: 0,
                    type: 2
                  },
                nodes: [
                    {
                      label: "Action successful note",
                      wf_node: 40003,
                      data: {
                        target: "ticket",
                        actions: [
                          {
                            name: "add_note",
                            body_html_add_note0: "<p>Successfully initiated the action to start instance '{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'</p>",
                            identity: "add_note0"
                          }
                        ]
                      }
                    },
                    {
                        label: "Instance started?",
                              wf_node: 20002,
                              data: {
                                all: [
                                  {
                                    evaluate_on: "70002",
                                    name: "meta.status_code",
                                    parent_type: "orchestration",
                                    parent_value: "70002",
                                    multilevel_key: "A2 - Start instance",
                                    multilevel_label: "A2.meta.status_code",
                                    operator: "greater_than",
                                    value: "199"
                                  },
                                  {
                                    evaluate_on: "70002",
                                    name: "meta.status_code",
                                    parent_type: "orchestration",
                                    parent_value: "70002",
                                    multilevel_key: "A2 - Start instance",
                                    multilevel_label: "A2.meta.status_code",
                                    operator: "less_than",
                                    value: "299"
                                  }
                                ]
                              }
                      },
                      {
                        label: "Action failure note",
                        wf_node: 40009,
                        data: {
                          target: "ticket",
                          actions: [
                            {
                              name: "add_note",
                              body_html_add_note0: "<p style=\"\">Failed to start the instance '{{P2.root.item_id_43292}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                              identity: "add_note0"
                            }
                          ]
                        }
                      },
                      {
                        label: "Await instance status update",
                        wf_node: 80001,
                        data: {
                          based_on: { value: "1" },
                          title: "Await instance status update",
                          evaluate_on: "ticket",
                          name: "time_node",
                          time: { value: 60, format: "1" },
                          label_id: "1"
                        },
                        additional_config: {
                          type: 4
                        }
                      }
                  ]
                },
          {
                  wf_node: 3,
                  label: "Timer Node",
                  data: {
                    performer: {
                      type: "3"
                    },
                    events: [
                      {
                        name: "ticket_action",
                        value: "schedule"
                      }
                    ]
                  },
                  flow: {
                    3 => 70003,
                    70003 => 4
                  },
                  additional_config: {
                    visible: 0,
                    type: 4
                  },
                  nodes: [
                    {
                      label: "Describe instance status",
                      wf_node: 70003,
                      data: {
                        name: "trigger_app",
                        value: "describeInstanceStatus",
                        orch_config_type: 2,
                        orch_configs: "{{R3.source_account_id}}",
                        params: {
                          instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}",
                          region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                        },
                        app_name: "aws_cloud_discovery",
                        label_id: "3",
                        osr_config: {}
                      },
                      additional_config: {
                        type: 2
                      }
                    }
                  ]
                },
          {
                  wf_node: 4,
                  label: "Orchestration Listener",
                  data: {
                    performer: { type: "3" },
                    events: []
                  },
                  flow: {
                    4 => 20004,
                    20004 => {
                      0 => 40012,
                    1 => 40010
                  }
                },
                additional_config: {
                  visible: 0,
                  type: 2
                },
                nodes: [
                  {
                    label: "Instance started?",
                    wf_node: 20004,
                    data: {
                      any: [
                        {
                          evaluate_on: "70003",
                          name: "instance-state.name",
                          parent_type: "orchestration",
                          parent_value: "70003",
                          multilevel_key: "A3 - Describe instance status",
                          multilevel_label: "A3.instance-state.name",
                          operator: "is",
                          value: "running"
                        }
                      ]
                    }
                  },
                  {
                    label: "Set status as resolved ",
                    wf_node: 40010,
                    data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "status",
                          value: "4"
                        },
                        {
                          name: "add_note",
                          body_html_add_note1: "<p>Instance has been successfully started.</p>\n",
                          identity: "add_note1"
                        }
                      ]
                    }
                  },
                  {
                    label: "Failure note",
                    wf_node: 40012,
                    data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "add_note",
                          body_html_add_note0: "<p>Failed to verify if the instance status has started.</p><p><br></p><p>Details</p><p>Code: {{A3.meta.status_code}}</p><p>Message: {{A3.meta.system_message}}</p><p>Status: {{A3.instance-state.name}}</p>",
                          identity: "add_note0"
                        }
                      ]
                    }
                  }
            ]
          }
        ]
      },
      {
        name: "Reboot Instance - AWS",
        description: "Workflow for Rebooting Instance in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 3,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
          1 => {
            c: "1",
            r: "1"
          },
          60003 => {
            c: "4",
            r: "1"
          },
          50002 => {
            c: "5",
            r: "1"
          },
          70002 => {
            c: "6",
            r: "1"
          },
          40003 => {
            c: "8",
            r: "1"
          },
          20001 => {
            c: "2",
            r: "1"
          },
          20002 => {
            c: "7",
            r: "1"
          },
          40009 => {
            c: "7",
            r: "2"
          },
          70003 => {
            c: "9",
            r: "1"
          },
          20004 => {
            c: "10",
            r: "1"
          },
          40010 => {
            c: "11",
            r: "1"
          },
          20005 => {
            c: "3",
            r: "1"
          },
          40011 => {
            c: "3",
            r: "2"
          },
          40012 => {
            c: "10",
            r: "2"
          }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: {
                type: "3"
              },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              60003 => 50002,
              50002 => 70002,
              70002 => 2,
              20001 => {
                1 => 20005
              },
              20005 => {
                1 => 60003,
                0 => 40011
              }
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][2][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    region_43248: "us-west-2",
                    item_id_43292: "i-03f8ea916d06f8c21"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:virtual_machine]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:virtual_machine]}",
                          id: 1,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Reboot instance",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "rebootInstance",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}",
                    instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any reboot instance - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][2][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][2][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][2][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {
                type: "3"
              },
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              },
              40003 => 70003,
              70003 => 4
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
              {
                label: "Action successful note",
                wf_node: 40003,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Successfully initiated the action to reboot instance '{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'</p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              },
              {
                label: "Instance rebooted?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Reboot instance",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Reboot instance",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
              },
              {
                label: "Action failure note",
                wf_node: 40009,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p style=\"\">Failed to reboot the instance '{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              },
              {
                label: "Describe instance status",
                wf_node: 70003,
                data: {
                  name: "trigger_app",
                  value: "describeInstanceStatus",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "3",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              }
            ]
          },
          {
            wf_node: 4,
            label: "Orchestration Listener",
            data: {
              performer: {
                type: "3"
              },
              events: []
            },
            flow: {
              4 => 20004,
              20004 => {
                1 => 40010,
                0 => 40012
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
              {
                label: "Instance rebooted?",
                wf_node: 20004,
                data: {
                  any: [
                    {
                      evaluate_on: "70003",
                      name: "instance-state.name",
                      parent_type: "orchestration",
                      parent_value: "70003",
                      multilevel_key: "A3 - Describe instance status",
                      multilevel_label: "A3.instance-status.status",
                      operator: "is",
                      value: "running"
                    }
                  ]
                }
              },
              {
                label: "Set status as resolved",
                wf_node: 40010,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "status",
                      value: "4"
                    },
                    {
                      name: "add_note",
                      body_html_add_note1: "<p>Instance has been successfully rebooted.</p>\n",
                      identity: "add_note1"
                    }
                  ]
                }
              },
              {
                label: "Failure note",
                wf_node: 40012,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Failed to verify if the instance status has rebooted.</p><p><br></p><p>Details</p><p>Code: {{A3.meta.status_code}}</p><p>Message: {{A3.meta.system_message}}</p><p>Status: {{A3.instance-state.name}}</p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          }
        ]
      },
      {
        name: "Terminate Instance - AWS",
        description: "Workflow for Terminating Instance in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 4,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
          1 => {c: "1", r: "1"},
          60003 => {c: "4", r: "1"},
          50002 => {c: "5", r: "1"},
          70002 => {c: "6", r: "1"},
          40003 => {c: "8", r: "1"},
          20001 => {c: "2", r: "1"},
          20002 => {c: "7", r: "1"},
          40009 => {c: "7", r: "2"},
          80001 => {c: "9", r: "1"},
          70003 => {c: "10", r: "1"},
          20004 => {c: "11", r: "1"},
          40010 => {c: "12", r: "1"},
          20005 => {c: "3", r: "1"},
          40011 => {c: "3", r: "2"},
          40012 => {c: "11", r: "2"}
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: {type: "3"},
              events: [
                { name: modified_event_name('service_request'), value: "create" }
              ]
            },
            flow: {
              1 => 20001,
              60003 => 50002,
              50002 => 70002,
              70002 => 2,
              20001 => {
                1 => 20005
              },
              20005 => {
                1 => 60003,
                0 => 40011
              }
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][3][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:virtual_machine]}" => "i-03f8ea916d06f8c21"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:virtual_machine]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:virtual_machine]}",
                          id: 1,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Terminate instance",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "terminateInstance",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}",
                    instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any terminate instance - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][3][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][3][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][3][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              },
              40003 => 80001,
              80001 => 3
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
              {
                label: "Action successful note",
                wf_node: 40003,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Successfully initiated the action to terminate instance '{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'</p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              },
              {
                label: "Instance terminated?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Terminate instance",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Terminate instance",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
              },
              {
                label: "Action failure note",
                wf_node: 40009,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p style=\"\">Failed to terminate the instance '{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              },
              {
                label: "Await instance status update",
                wf_node: 80001,
                data: {
                  based_on: {value: "1"},
                  title: "Await instance status update",
                  evaluate_on: "ticket",
                  name: "time_node",
                  time: {value: 60, format: "1"},
                  label_id: "1"
                },
                additional_config: {
                  type: 4
                }
              }
            ]
          },
          {
            wf_node: 3,
            label: "Timer Node",
            data: {
              performer: {type: "3"},
              events: [
                {name: "ticket_action", value: "schedule"}
              ]
            },
            flow: {
              3 => 70003,
              70003 => 4
            },
            additional_config: {
              visible: 0,
              type: 4
            },
            nodes: [
              {
                label: "Describe instance status",
                wf_node: 70003,
                data: {
                  name: "trigger_app",
                  value: "describeInstanceStatus",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "3",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              }
            ]
          },
          {
            wf_node: 4,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              4 => 20004,
              20004 => {
                1 => 40010,
                0 => 40012
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
              {
                label: "Instance terminated?",
                wf_node: 20004,
                data: {
                  any: [
                    {
                      evaluate_on: "70003",
                      name: "meta.system_message",
                      parent_type: "orchestration",
                      parent_value: "70003",
                      multilevel_key: "A3 - Describe instance status",
                      multilevel_label: "A3.meta.system_message",
                      operator: "contains",
                      value: "Did not find instance status"
                    }
                  ]
                }
              },
              {
                label: "Set status as resolved",
                wf_node: 40010,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "status",
                      value: "4"
                    },
                    {
                      name: "add_note",
                      body_html_add_note1: "<p>Instance has been successfully terminated.</p>\n",
                      identity: "add_note1"
                    }
                  ]
                }
              },
              {
                label: "Failure note",
                wf_node: 40012,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Failed to verify if the instance status has been terminated.</p><p><img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p><br><p>Details</p><p>Code: {{A3.meta.status_code}}</p><p>Message: {{A3.meta.system_message}}</p><p>Status: {{A3.instance-state.name}}</p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          }
        ]
      },
      {
        name: "Resize Instance - AWS",
        description: "Workflow for Resizing Instance in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 5,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
              additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" }
              },
          events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][4][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:virtual_machine]}" => "i-03f8ea916d06f8c21"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 2,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:virtual_machine]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:virtual_machine]}",
                          id: 6,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
            },
            {
              label: "Modify instance attribute",
              wf_node: 70002,
              data: {
                name: "trigger_app",
                value: "modifyInstanceAttribute",
                orch_config_type: 2,
                orch_configs: "{{R3.source_account_id}}",
                params: {
                  region: "{{P2.root.region_#{ci_type_id[:cloud]}}}",
                  instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}",
                  instance_type: "#{get_dependent_placeholder(data_ids[service_items[:aws_discovery][4][:name]], "instance_type", 1)}"
                },
                      app_name: "aws_cloud_discovery",
                      label_id: "2",
                      osr_config: {}
              },
                  additional_config: {
                      type: 2
                    }
            },
            {
              label: "Ticket fields.requested items includes any resize instance - aws ",
              wf_node: 20001,
                  data: {
                      any: [
                        {
                          evaluate_on: "ticket",
                          name: "requested_catalog_items",
                          parent_value: "",
                          multilevel_key: "Ticket Fields",
                          multilevel_label: "Ticket Fields.Requested items",
                          operator: "includes_any",
                          value: [catalog_items_id[service_items[:aws_discovery][4][:name]]],
                          subconditions: {}
                        }
                      ]
                    }
            },
            {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][4][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][4][:name]]}" => [
                        {
                              name: "cf_instance_family_#{Account.current.id}",
                              operator: "is",
                              value: "--",
                              rule_type: "nested_rule",
                              nested_rules: [
                                {
                                  name: "cf_01_instance_type_#{Account.current.id}",
                                  value: "--"
                                }
                              ],
                              field_type: "nested_field"
                        },
                        {
                              name: "cf_asset_#{Account.current.id}",
                              operator: "is_not_empty",
                              field_type: "custom_lookup_bigint",
                              getter: "lookup_field",
                              data_source: "assets"
                        }
                      ]
                    }
                  }
                ]
              }
            },
            {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' or 'VM series' lookup is absent.</p>\n",
                      identity: "add_note0"
                    }
                ]
              }
            }
          ]
        },
        {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: { type: "3" },
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                0 => 40009,
                1 => 40003
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
              {
                label: "Action successful note",
                wf_node: 40003,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p><span style=\"\">Instance </span>'{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'<span style=\"\"> has been successfully resized.</span></p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                      identity: "add_note0"
                    },
                    {
                      name: "status",
                      value: "4"
                    }
                 ]
               }
              },
              {
                label: "Instance resize?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Resize instance",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Resize instance",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
              },
              {
                label: "Failure note",
                wf_node: 40009,
                data: {
                  target: "ticket",
                  actions: [
                  {
                      name: "add_note",
                      body_html_add_note0: "<p style=\"\">Failed to resize the instance '{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          }
        ]
      },
      {
        name: "Delete Disk - AWS",
        description: "Workflow for Deleting Disk in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 6,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" }
          },
          events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][5][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:volume]}" => "vol-0f524bd7bb299566c"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:volume]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:volume]}",
                          id: 1,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Delete volume",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "deleteVolume",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    volume_id:  "{{P2.root.item_id_#{ci_type_id[:volume]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any delete disk - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][5][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][5][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][5][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
            {
              label: "Action successful note",
              wf_node: 40003,
              data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "add_note",
                          body_html_add_note0: "<p>Successfully deleted disk '{{P2.root.item_id_#{ci_type_id[:volume]}}}'</p>\n",
                          identity: "add_note0"
                        },
                  {
                    name: "status",
                    value: "4"
                  }
                ]
              }
            },
            {
                label: "Disk deleted?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete Volume",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete Volume",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
            },
            {
              label: "Action failure note",
              wf_node: 40009,
              data: {
                target: "ticket",
                actions: [
                  {
                    name: "add_note",
                    body_html_add_note0: "<p style=\"\">Failed to delete the disk '{{P2.root.item_id_#{ci_type_id[:volume]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                    identity: "add_note0"
                  }
                ]
              }
            }
          ]
          }
        ]
      },
      {
        name: "Delete Image - AWS",
        description: "Workflow for Deleting Image in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 7,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][6][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:image]}" => "ami-04d8513e64ed82676"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:image]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:image]}",
                          id: 1,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Deregister image",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "deregisterImage",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    image_id:  "{{P2.root.item_id_#{ci_type_id[:image]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any delete image - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][6][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][6][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][6][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
            {
              label: "Action successful note",
              wf_node: 40003,
              data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "add_note",
                          body_html_add_note0: "<p>Successfully deleted image '{{P2.root.item_id_#{ci_type_id[:image]}}}'</p>\n",
                          identity: "add_note0"
                        },
                  {
                    name: "status",
                    value: "4"
                  }
                ]
              }
            },
            {
                label: "Image deleted?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Deregister Image",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Deregister Image",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
            },
            {
              label: "Action failure note",
              wf_node: 40009,
              data: {
                target: "ticket",
                actions: [
                  {
                    name: "add_note",
                    body_html_add_note0: "<p style=\"\">Failed to delete the image '{{P2.root.item_id_#{ci_type_id[:image]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                    identity: "add_note0"
                  }
                ]
              }
            }
          ]
          }
        ]
      },
      {
        name: "Delete Security Group - AWS",
        description: "Workflow for Deleting Security Group in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 8,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][7][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:security_group]}" => "sg-0d98c838a9b4d6282"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:security_group]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:security_group]}",
                          id: 1,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Delete security group by id",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "deleteSecurityGroupById",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    group_id:  "{{P2.root.item_id_#{ci_type_id[:security_group]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any delete security group - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][7][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][7][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][7][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
            {
              label: "Action successful note",
              wf_node: 40003,
              data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "add_note",
                          body_html_add_note0: "<p>Successfully deleted security group '{{P2.root.item_id_#{ci_type_id[:security_group]}}}'</p>\n",
                          identity: "add_note0"
                        },
                  {
                    name: "status",
                    value: "4"
                  }
                ]
              }
            },
            {
                label: "Security Group deleted?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete security group by id",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete security group by id",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
            },
            {
              label: "Action failure note",
              wf_node: 40009,
              data: {
                target: "ticket",
                actions: [
                  {
                    name: "add_note",
                    body_html_add_note0: "<p style=\"\">Failed to delete the security group '{{P2.root.item_id_#{ci_type_id[:security_group]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                    identity: "add_note0"
                  }
                ]
              }
            }
            ]
          }
        ]
      },
      {
        name: "Delete Key Pair - AWS",
        description: "Workflow for Deleting Key Pair in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 9,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][8][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:key_pair]}" => "key-00a5e61881e993a98",
                    "item_name_#{ci_type_id[:key_pair]}"=>"test"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:key_pair]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:key_pair]}",
                          id: 1,
                          c: []
                        },
                        {
                          n: "item_name_#{ci_type_id[:key_pair]}",
                          t: 0,
                          p: "$.item_name_#{ci_type_id[:key_pair]}",
                          id: 2,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Delete key pair",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "deleteKeyPair",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    key_name: "{{P2.root.item_name_#{ci_type_id[:key_pair]}}}",
                    key_pair_id: "{{P2.root.item_id_#{ci_type_id[:key_pair]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any delete key pair - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][8][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][8][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][8][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                  label: "Mandatory input absent note",
                  wf_node: 40011,
                  data: {
                    target: "ticket",
                    actions: [
                      {
                        name: "add_note",
                        body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                        identity: "add_note0"
                      }
                    ]
                  }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
            {
              label: "Action successful note",
              wf_node: 40003,
              data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "add_note",
                          body_html_add_note0: "<p>Successfully deleted key pair '{{P2.root.item_id_#{ci_type_id[:key_pair]}}}'</p>\n",
                          identity: "add_note0"
                        },
                        {
                          name: "status",
                          value: "4"
                        }
                ]
              }
            },
            {
                label: "Key Pair deleted?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete key pair",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete key pair",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
              },
              {
                label: "Action failure note",
                wf_node: 40009,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p style=\"\">Failed to delete the key pair '{{P2.root.item_id_#{ci_type_id[:key_pair]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          }
        ]
      },
      {
        name: "Delete Subnet - AWS",
        description: "Workflow for Deleting Subnet in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 10,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][9][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:subnet]}" => "subnet-23004c08"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:subnet]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:subnet]}",
                          id: 1,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Delete subnet",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "deleteSubnet",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    subnet_id: "{{P2.root.item_id_#{ci_type_id[:subnet]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any delete subnet - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][9][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][9][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][9][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
              ]
            },
           {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
            {
              label: "Action successful note",
              wf_node: 40003,
              data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "add_note",
                          body_html_add_note0: "<p>Successfully deleted subnet '{{P2.root.item_id_#{ci_type_id[:subnet]}}}'</p>\n",
                          identity: "add_note0"
                        },
                  {
                    name: "status",
                    value: "4"
                  }
                ]
              }
            },
            {
                label: "Subnet deleted?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete subnet",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete subnet",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
            },
            {
              label: "Action failure note",
              wf_node: 40009,
              data: {
                target: "ticket",
                actions: [
                  {
                    name: "add_note",
                    body_html_add_note0: "<p style=\"\">Failed to delete the subnet '{{P2.root.item_id_#{ci_type_id[:subnet]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                    identity: "add_note0"
                  }
                ]
              }
            }
            ]
          }
        ]
      },
      {
        name: "Delete VPC - AWS",
        description: "Workflow for Deleting VPC in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 11,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
              nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][10][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:vpc]}" => "vpc-3cbed744"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:vpc]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:vpc]}",
                          id: 1,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Delete a vpc",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "deleteVpc",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    vpc_id: "{{P2.root.item_id_#{ci_type_id[:vpc]}}}",
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any delete vpc - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][10][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][10][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][10][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
              ]
            },
           {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
            {
              label: "Action successful note",
              wf_node: 40003,
              data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "add_note",
                          body_html_add_note0: "<p>Successfully deleted vpc '{{P2.root.item_id_#{ci_type_id[:vpc]}}}'</p>\n",
                          identity: "add_note0"
                        },
                  {
                    name: "status",
                    value: "4"
                  }
                ]
              }
            },
            {
                label: "VPC deleted?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete a vpc",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Delete a vpc",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
            },
            {
              label: "Action failure note",
              wf_node: 40009,
              data: {
                target: "ticket",
                actions: [
                  {
                    name: "add_note",
                    body_html_add_note0: "<p style=\"\">Failed to delete the vpc '{{P2.root.item_id_#{ci_type_id[:vpc]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                    identity: "add_note0"
                  }
                ]
              }
            }
            ]
          }
        ]
      },
      {
        name: "Detach Disk - AWS",
        description: "Workflow for Detaching Disk in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 12,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
                1 => { c: "1", r: "1" },
                20001 => { c: "2", r: "1" },
                20002 => { c: "7", r: "1" },
                20004 => { c: "11", r: "1" },
                20005 => { c: "3", r: "1" },
                40003 => { c: "8", r: "1" },
                40009 => { c: "7", r: "2" },
                40010 => { c: "12", r: "1" },
                40011 => { c: "3", r: "2" },
                40012 => { c: "11", r: "2" },
                50002 => { c: "5", r: "1" },
                60003 => { c: "4", r: "1" },
                70002 => { c: "6", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                {
                  name: modified_event_name('service_request'),
                  value: "create"
                }
              ]
            },
            flow: {
              1 => 20001,
              20001 => {
                1 => 20005
              },
              20005 => {
                0 => 40011,
                1 => 60003
              },
              50002 => 70002,
              60003 => 50002,
              70002 => 2
            },
            additional_config: nil,
              nodes: [
              {
                label: "Read from assets",
                wf_node: 60003,
                data: {
                  all: [
                    {
                      name: "display_id",
                      operator: "is",
                      value: "#{get_placeholder(data_ids[service_items[:aws_discovery][11][:name]], 'asset_id')}"
                    }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse CI Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: {
                    "region_#{ci_type_id[:cloud]}" => "us-west-2",
                    "item_id_#{ci_type_id[:volume]}" => "i-03f8ea916d06f8c21"
                  },
                  title: "Parse CI Fields",
                  output_data: [
                    {
                      n: "root",
                      t: 0,
                      p: "$",
                      id: nil,
                      c: [
                        {
                          n: "region_#{ci_type_id[:cloud]}",
                          t: 0,
                          p: "$.region_#{ci_type_id[:cloud]}",
                          id: 0,
                          c: []
                        },
                        {
                          n: "item_id_#{ci_type_id[:volume]}",
                          t: 0,
                          p: "$.item_id_#{ci_type_id[:volume]}",
                          id: 1,
                          c: []
                        }
                      ]
                    }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Detach volume",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "detachVolume",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: {
                    region: "{{P2.root.region_#{ci_type_id[:cloud]}}}",
                    volume_id: "{{P2.root.item_id_#{ci_type_id[:volume]}}}"
                  },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: {
                  type: 2
                }
              },
              {
                label: "Ticket fields.requested items includes any detach disk - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][11][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][11][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][11][:name]]}" => [
                          {
                            name: "cf_asset_#{Account.current.id}",
                            operator: "is_not_empty",
                            field_type: "custom_lookup_bigint",
                            getter: "lookup_field",
                            data_source: "assets"
                          }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input 'Asset' lookup is absent.<img id=\"cursor\" width=\"0\" height=\"0\" rel=\"cursor\" src=\"data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==\" style=\"display: none;\"></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: {type: "3"},
              events: []
            },
            flow: {
              2 => 20002,
              20002 => {
                1 => 40003,
                0 => 40009
              }
            },
            additional_config: {
              visible: 0,
              type: 2
            },
            nodes: [
            {
              label: "Action successful note",
              wf_node: 40003,
              data: {
                      target: "ticket",
                      actions: [
                        {
                          name: "add_note",
                          body_html_add_note0: "<p>Successfully detached disk '{{P2.root.item_id_#{ci_type_id[:volume]}}}'</p>\n",
                          identity: "add_note0"
                        },
                  {
                    name: "status",
                    value: "4"
                  }
                ]
              }
            },
            {
                label: "Disk detached?",
                wf_node: 20002,
                data: {
                  all: [
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Detach volume",
                      multilevel_label: "A2.meta.status_code",
                      operator: "greater_than",
                      value: "199"
                    },
                    {
                      evaluate_on: "70002",
                      name: "meta.status_code",
                      parent_type: "orchestration",
                      parent_value: "70002",
                      multilevel_key: "A2 - Detach volume",
                      multilevel_label: "A2.meta.status_code",
                      operator: "less_than",
                      value: "299"
                    }
                  ]
                }
            },
            {
              label: "Action failure note",
              wf_node: 40009,
              data: {
                target: "ticket",
                actions: [
                  {
                    name: "add_note",
                    body_html_add_note0: "<p style=\"\">Failed to detach the disk '{{P2.root.item_id_#{ci_type_id[:volume]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                    identity: "add_note0"
                  }
                ]
              }
            }
            ]
          }
        ]
      },
      {
        name: "Attach Disk - AWS",
        description: "Workflow for Attaching Disk in AWS using Take Action",
        status: Workflow::STATES[:active],
        position: @wf_position + 13,
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        additional_config: {
          1 => { c: "1", r: "1" },
          60003 => { c: "4", r: "1" },
          50002 => { c: "5", r: "1" },
          70002 => { c: "8", r: "1" },
          40003 => { c: "11", r: "1" },
          20001 => { c: "2", r: "1" },
          20002 => { c: "10", r: "1" },
          40009 => { c: "10", r: "2" },
          20005 => { c: "3", r: "1" },
          40011 => { c: "3", r: "2" },
          60004 => { c: "6", r: "1" },
          50003 => { c: "7", r: "1" },
          40013 => { c: "9", r: "1" }
        },
        events: [
          {
            wf_node: 1,
            label: "#{sr_name.capitalize} is raised ",
            data: {
              performer: { type: "3" },
              events: [
                { name: modified_event_name('service_request'), value: "create" }
              ]
            },
            flow: {
              1 => 20001,
              60003 => 50002,
              50002 => 60004,
              70002 => 2,
              20001 => { 1 => 20005 },
              20005 => { 1 => 60003, 0 => 40011 },
              60004 => 50003,
              50003 => 70002
            },
            additional_config: nil,
            nodes: [
              {
                label: "Read instance details from assets",
                wf_node: 60003,
                data: {
                  all: [
                    { name: "display_id", operator: "is", value: "#{get_placeholder(data_ids[service_items[:aws_discovery][12][:name]], 'target_instance_asset_id')}" }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "3"
                }
              },
              {
                label: "Parse Instance Fields",
                wf_node: 50002,
                data: {
                  source: "{{R3.custom_fields}}",
                  json_payload: { "region_#{ci_type_id[:cloud]}": "us-east-1", "cd_availability_zone_#{ci_type_id[:cloud]}": "us-east-1d", "item_id_#{ci_type_id[:virtual_machine]}": "i-0252851bbb323041e" },
                  title: "Parse Instance Fields",
                  output_data: [
                    { n: "root", t: 0, p: "$", id: nil, c: [ { n: "region_#{ci_type_id[:cloud]}", t: 0, p: "$.region_#{ci_type_id[:cloud]}", id: 0, c: [] }, { n: "cd_availability_zone_#{ci_type_id[:cloud]}", t: 0, p: "$.cd_availability_zone_#{ci_type_id[:cloud]}", id: 1, c: [] }, { n: "item_id_#{ci_type_id[:virtual_machine]}", t: 0, p: "$.item_id_#{ci_type_id[:virtual_machine]}", id: 2, c: [] } ] }
                  ],
                  label_id: "2"
                }
              },
              {
                label: "Attach volume",
                wf_node: 70002,
                data: {
                  name: "trigger_app",
                  value: "attachVolume",
                  orch_config_type: 2,
                  orch_configs: "{{R3.source_account_id}}",
                  params: { region: "{{P2.root.region_#{ci_type_id[:cloud]}}}", instance_id: "{{P2.root.item_id_#{ci_type_id[:virtual_machine]}}}", volume_id: "{{P3.root.item_id_#{ci_type_id[:volume]}}}", device_name: "#{get_placeholder(data_ids[service_items[:aws_discovery][12][:name]], 'device_name')}" },
                  app_name: "aws_cloud_discovery",
                  label_id: "2",
                  osr_config: {}
                },
                additional_config: { type: 2 }
              },
              {
                label: "Ticket fields.requested items includes any attach disk - aws ",
                wf_node: 20001,
                data: {
                  any: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][12][:name]]],
                      subconditions: {}
                    }
                  ]
                }
              },
              {
                label: "Check mandatory inputs",
                wf_node: 20005,
                data: {
                  all: [
                    {
                      evaluate_on: "ticket",
                      name: "requested_catalog_items",
                      parent_value: "",
                      multilevel_key: "Ticket Fields",
                      multilevel_label: "Ticket Fields.Requested items",
                      operator: "includes_any",
                      value: [catalog_items_id[service_items[:aws_discovery][12][:name]]],
                      subconditions: {
                        "#{catalog_items_id[service_items[:aws_discovery][12][:name]]}" => [
                          { name: "cf_target_instance_asset_#{Account.current.id}", operator: "is_not_empty", field_type: "custom_lookup_bigint", getter: "lookup_field", data_source: "assets" },
                          { name: "cf_device_name_#{Account.current.id}", operator: "is_not_empty", field_type: "custom_text" },
                          { name: "cf_asset_#{Account.current.id}", operator: "is_not_empty", field_type: "custom_lookup_bigint", getter: "lookup_field", data_source: "assets" }
                        ]
                      }
                    }
                  ]
                }
              },
              {
                label: "Mandatory input absent note",
                wf_node: 40011,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Mandatory input(s) is absent.</p><p><br></p><p>Provided inputs:</p><p>Target Instance: #{get_placeholder(data_ids[service_items[:aws_discovery][12][:name]], 'target_instance_asset')} <br></p><p>Disk: #{get_placeholder(data_ids[service_items[:aws_discovery][12][:name]], 'asset')}<br></p><p>Device Name: #{get_placeholder(data_ids[service_items[:aws_discovery][12][:name]], 'device_name')}<br></p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              },
              {
                label: "Read disk details from assets",
                wf_node: 60004,
                data: {
                  all: [
                    { name: "display_id", operator: "is", value: "#{get_placeholder(data_ids[service_items[:aws_discovery][12][:name]], 'asset_id')}" }
                  ],
                  evaluate_on: "asset_fields",
                  order_by: "DESC",
                  sort_by: "updated_at",
                  evaluate_type: "assets",
                  label_id: "4"
                }
              },
              {
                label: "Parse Disk Fields",
                wf_node: 50003,
                data: {
                  source: "{{R4.custom_fields}}",
                  json_payload: { "region_#{ci_type_id[:cloud]}": "us-east-1", "cd_availability_zone_#{ci_type_id[:cloud]}": "us-east-1d", "item_id_#{ci_type_id[:volume]}": "vol-02c57f1dd7a7bf35a" },
                  title: "Parse Disk Fields",
                  output_data: [
                    { n: "root", t: 0, p: "$", id: nil, c: [ { n: "region_#{ci_type_id[:cloud]}", t: 0, p: "$.region_#{ci_type_id[:cloud]}", id: 0, c: [] }, { n: "cd_availability_zone_#{ci_type_id[:cloud]}", t: 0, p: "$.cd_availability_zone_#{ci_type_id[:cloud]}", id: 1, c: [] }, { n: "item_id_#{ci_type_id[:volume]}", t: 0, p: "$.item_id_#{ci_type_id[:volume]}", id: 2, c: [] } ] }
                  ],
                  label_id: "3"
                }
              }
            ]
          },
          {
            wf_node: 2,
            label: "Orchestration Listener",
            data: {
              performer: { type: "3" },
              events: []
            },
            flow: {
              2 => 40013,
              20002 => { 1 => 40003, 0 => 40009 },
              40013 => 20002
            },
            additional_config: { visible: 0, type: 2 },
            nodes: [
              {
                label: "Action successful note",
                wf_node: 40003,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p>Successfully attached Disk '{{P3.root.item_id_#{ci_type_id[:volume]}}}'</p>\n",
                      identity: "add_note0"
                    },
                    {
                      name: "status",
                      value: "4"
                    }
                  ]
                }
              },
              {
                label: "Disk attached?",
                wf_node: 20002,
                data: {
                  all: [
                    { evaluate_on: "70002", name: "meta.status_code", parent_type: "orchestration", parent_value: "70002", multilevel_key: "A2 - Attach volume", multilevel_label: "A2.meta.status_code", operator: "greater_than", value: "199" },
                    { evaluate_on: "70002", name: "meta.status_code", parent_type: "orchestration", parent_value: "70002", multilevel_key: "A2 - Attach volume", multilevel_label: "A2.meta.status_code", operator: "less_than", value: "299" }
                  ]
                }
              },
              {
                label: "Action failure note",
                wf_node: 40009,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p style=\"\">Failed to attach the Disk '{{P3.root.item_id_#{ci_type_id[:volume]}}}'</p><p style=\"\"><br></p><p style=\"\"><b>Error details</b></p><p style=\"\">Status code: {{A2.meta.status_code}}</p><p style=\"\">Cause: {{A2.meta.system_message}}</p><p><span style=\"font-size: 14px; font-weight: 400;\"></span><br></p>\n",
                      identity: "add_note0"
                    }
                  ]
                }
              },
              {
                label: "Add attachment status note ",
                wf_node: 40013,
                data: {
                  target: "ticket",
                  actions: [
                    {
                      name: "add_note",
                      body_html_add_note0: "<p><br></p>Disk attachment action initiated. <br><p>Status code: {{A2.meta.status_code}}<br></p><p> Message: {{A2.meta.system_message}}<br></p>",
                      identity: "add_note0"
                    }
                  ]
                }
              }
            ]
          }
        ]
      }
    ] if Account.current.itam_deprecated_cloud_actions?
    items
  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize, Metrics/MethodLength

  def get_level1_choices(instance_types)
    choices = []
    dependent_ids = get_dependent_ids(instance_types)
    instance_types.each_with_index do |(key, _value), index|
      choices.push(
        {
          "id": "#{key.to_s}_#{Array(instance_types)[0, index].flatten.size}",
          "value": key.to_s,
          "position": index + 1,
          "dependent_ids": {
            "choice": dependent_ids[key]
          }
        }
      )
    end
    choices
  end

  def get_level2_choices(instance_types)
    choices = []
    dependent_ids = get_dependent_ids(instance_types)
    dependent_ids.each do |key, value|
      label_value = instance_types[key]
      value.each_with_index do |id, index|
        choices.push(
          {
            "id": id,
            "value": label_value[index],
            "position": choices.size + 1
          }
        )
      end
    end
    choices
  end

  def get_dependent_ids(instance_types)
    dependent_ids = {}
    instance_types.each_with_index do |(key, value), _index|
      dependent_ids[key] = value.map.with_index do |each, ind|
         "#{each}_#{dependent_ids.flatten(2).size + ind + 1}"
        end
    end
    dependent_ids
  end

  def catalog_items_id
    @catalog_items_id ||= {}
  end

  def get_placeholder(id, name)
    return "{{ticket.ri_#{id}_cf_#{name}}}"
  end

  def get_dependent_placeholder(id, name, level)
    if level.eql?(1)
      return "{{ticket.ri_#{id}_cf_01_#{name}}}"
    else
      return "{{ticket.ri_#{id}_cf_04_#{name}}}"
    end
  end

  def ci_type_id
    @ci_type_ids ||= {}
  end

  def fetch_ci_type_id
    asset_types = [:cloud, :virtual_machine, :volume, :aws_vm, :azure_vm, :image, :aws_image, :azure_image, :azure_network_interface, :aws_disk, :azure_disk, :aws_subnet, :aws_vpc, :aws_security_group, :aws_key_pair, :key_pair, :subnet, :security_group, :vpc]
    asset_types.each do |each_item|
      begin
        ci_type_id[each_item] = Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[each_item] })&.id.to_s
      rescue => ex
        Rails.logger.error("Asset type #{each_item} not available. Account ID: #{Account.current.id}: #{ex.message}")
      end
    end
  end

  def modified_event_name(event_name)
    'ticket_action'
  end

  def incident_name
    @incident_name ||= 'ticket'
  end

  def sr_name
    @sr_name ||= 'ticket'
  end
end
