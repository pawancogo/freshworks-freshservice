# frozen_string_literal: true
module Spec
  module Lib
    module ActivitiesLog
      module Transformers
        module LoopActivityHelper
          def pause_resume_iteration_case1
            {
              'actor' => {'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14},
              'timestamp' => 1756962375804,
              'object' => {'type' => 'ticket', 'id' => 16},
              'account_id' => '10000019',
              'content' => {
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'Workflow ',
                  'changes' => {
                    '85002_0' => {'85002_1756962375_e2cb4b5f' => 0},
                    '85002_1' => {'85002_1756962333_7f7a1e50_1' => 1}
                  },
                  'id' => 12,
                  'properties' => {'current_event_name' => 'Web Request Response'},
                  'loop_changes' => [
                    {
                      'loop_info' => {'execution_id' => '85002_1756962333_7f7a1e50_1', 'current_iteration' => 1, 'total_iteration' => 3, 'node_label' => 'Iterate on Ticket Multi lookup'},
                      'execution_id' => '85002_1756962333_7f7a1e50_1',
                      'hidden_event_response' => nil,
                      'changes' => {
                        'webrequest' => {
                          'node_name' => 'Fetch Change - Webrequest 3', 'status' => true
                        }
                      },
                      'waiting_event_names' => ['Web Request Response']
                    },
                    {
                      'loop_info' => {'execution_id' => '85002_1756962375_e2cb4b5f', 'current_iteration' => 0, 'total_iteration' => 3, 'node_label' => 'Iterate on Ticket Multi lookup'},
                      'execution_id' => '85002_1756962375_e2cb4b5f',
                      'hidden_event_response' => 'Web Request Response',
                      'changes' => {
                        'send_email_to' => [
                          {
                            'agent_groups' => [],
                            'email_bcc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'users' => [],
                            'requester_groups' => [],
                            'cc_emails' => {},
                            'email_cc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'cabs' => [],
                            'external_emails' => ['narendran.velmurugan@freshworks.com']
                          }
                        ]
                      },
                      'waiting_event_names' => nil
                    }
                  ],
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def loop_invalid_collection_activity
            {
              'actor' => {
                'id' => 0,
                'name' => 'Ticket Workflow',
                'type' => 14
              },
              'timestamp' => 1_762_251_383_504,
              'object' => {
                'type' => 'ticket',
                'id' => 227
              },
              'account_id' => '1620000878',
              'content' => {
                'changes' => {
                  'priority' => [
                    2,
                    4
                  ],
                  'urgency_name' => %w[
                    low
                    High
                  ],
                  'priority_name' => %w[
                    medium
                    Urgent
                  ],
                  'due_by' => [
                    '2025-11-07T12:45:20+05:30',
                    '2025-11-05T10:45:23+05:30'
                  ],
                  'urgency' => [
                    1,
                    3
                  ]
                },
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'Copy of Multi loop',
                  'changes' => {
                    'priority' => {
                      'id' => '4',
                      'name' => 'Urgent'
                    },
                    'loop_invalid_collection' => {
                      'args' => 'Loop1'
                    },
                    'add_note' => [
                      {
                        'private' => 0,
                        'to_emails' => []
                      }
                    ],
                    'urgency' => {
                      'id' => '3',
                      'name' => 'High'
                    },
                    'expression' => [
                      {
                        'node_name' => '2==2',
                        'status' => true
                      }
                    ]
                  },
                  'id' => 39_524,
                  'properties' => {
                    'current_event_name' => 'Web Request Response'
                  },
                  'pop_workflow_ends' => nil,
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def loop_invalid_task_activity
            {
              'actor' => {
                'id' => 0,
                'name' => 'Task Workflow',
                'type' => 18
              },
              'timestamp' => 1_762_253_031_173,
              'object' => {
                'type' => 'ticket',
                'id' => 228
              },
              'account_id' => '1620000878',
              'content' => {
                'actor_name' => 'Task Workflow',
                'system_changes' => {
                  'name' => 'Task - Invalid iterator',
                  'changes' => {
                    'update_task' => {
                      'status' => {
                        'id' => '2',
                        'name' => 'inprogress'
                      },
                      'loop_invalid_collection' => {
                        'args' => 'Parser iterator'
                      },
                      'properties' => {
                        'title' => 'task',
                        'display_id' => 'TSK-33'
                      }
                    }
                  },
                  'id' => 39_861,
                  'properties' => {
                    'current_event_name' => 'Task is created '
                  },
                  'pop_workflow_ends' => nil,
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def loop_invalid_change_activity
            {
              'actor' => {
                'id' => 0,
                'name' => 'Change Workflow',
                'type' => 16
              },
              'timestamp' => 1_762_252_338_105,
              'object' => {
                'type' => 'change',
                'id' => 3
              },
              'account_id' => '1620000878',
              'content' => {
                'changes' => {
                  'priority' => [
                    1,
                    4
                  ],
                  'updated_at' => [
                    '2025-11-04T16:02:17+05:30',
                    '2025-11-04T16:02:18+05:30'
                  ],
                  'priority_name' => [
                    '*',
                    'Urgent'
                  ]
                },
                'actor_name' => 'Change Workflow',
                'system_changes' => {
                  'name' => 'Invalid iterator - Change',
                  'changes' => {
                    'add_note' => [
                      {
                        'private' => false,
                        'to_emails' => []
                      }
                    ],
                    'priority' => {
                      'id' => '4',
                      'name' => 'Urgent'
                    },
                    'loop_invalid_collection' => {
                      'args' => 'User ID iterator'
                    }
                  },
                  'id' => 39_859,
                  'properties' => {
                    'current_event_name' => 'Change is created '
                  },
                  'pop_workflow_ends' => nil,
                  'workspace_id' => 2
                }
              },
              'action' => 'change_update'
            }
          end

          def subflow_approval_as_leaf_node
            {
              'actor' => {
                'id' => 0,
                'name' => 'Ticket Workflow',
                'type' => 14
              },
              'timestamp' => 1_761_816_291_723,
              'object' => {
                'type' => 'ticket',
                'id' => 224
              },
              'account_id' => '1620000878',
              'content' => {
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'Copy of Multi loop',
                  'changes' => {
                    '85002_1' => {
                      '85002_1761816291_e5ba247c_1' => 0
                    }
                  },
                  'subflow_changes' => [
                    {
                      'execution_id' => '90001_1761816291_44bfa636',
                      'hidden_event_response' => nil,
                      'changes' => {
                        'send_approval_mail_to_group' => [
                          {
                            'approval_group_name' => 'subflow appr'
                          }
                        ],
                        'priority' => {
                          'id' => '4',
                          'name' => 'Urgent'
                        }
                      },
                      'meta' => {
                        'approval_as_leaf' => true
                      },
                      'waiting_event_names' => nil,
                      'subflow_info' => {
                        'workflow_id' => 38_031,
                        'workflow_name' => 'SF leaf approval',
                        'workspace_id' => 2,
                        'execution_id' => '90001_1761816291_44bfa636'
                      }
                    }
                  ],
                  'id' => 39_171,
                  'properties' => {
                    'current_event_name' => 'Web Request Response'
                  },
                  'pop_workflow_ends' => true,
                  'loop_changes' => [
                    {
                      'loop_info' => {
                        'execution_id' => '85002_1761816291_e5ba247c_1',
                        'total_iteration' => 5,
                        'iteration_start' => true,
                        'iteration_end' => false,
                        'meta' => {
                          'subflow' => {
                            'sf_approval_as_leaf' => true
                          }
                        },
                        'node_label' => 'Loop1',
                        'current_iteration' => 1
                      },
                      'execution_id' => '85002_1761816291_e5ba247c_1',
                      'hidden_event_response' => nil,
                      'changes' => {
                        '90001' => {
                          '90001_1761816291_44bfa636' => 0
                        }
                      },
                      'waiting_event_names' => nil
                    }
                  ],
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def pause_resume_iteration_activity
            {
              'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
              'timestamp': 1756962398951,
              'object' => { 'type' => 'ticket', 'id' => 16 },
              'account_id' => '10000019',
              'content' => {
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'Workflow',
                  'changes' => {
                    '85002_0' => { '85002_1756962398_54953705' => 0 },
                    '85002_1' => { '85002_1756962392_c251a417_2' => 1}
                  },
                  'id' => 12,
                  'properties' => { 'current_event_name' => 'Web Request Response' },
                  'loop_changes' => [
                    {
                      'loop_info' => { 'execution_id' => '85002_1756962392_c251a417_2', 'current_iteration' => 2, 'total_iteration' => 3, 'node_label' => 'Iterate on Ticket Multi lookup' },
                      'execution_id' => '85002_1756962392_c251a417_2',
                      'hidden_event_response' => nil,
                      'changes' => {
                        'webrequest' => { 'node_name' => 'Fetch Change - Webrequest 3', 'status' => true }
                      },
                      'waiting_event_names' => ['Web Request Response']
                    },
                    {
                      'loop_info' => { 'execution_id' => nil, 'current_iteration' => 1, 'total_iteration' => 3, 'node_label' => 'Iterate on Ticket Multi lookup' },
                      'execution_id' => '85002_1756962398_54953705',
                      'hidden_event_response' => 'Web Request Response',
                      'changes' => {
                        'send_email_to' => [
                          {
                            'agent_groups' => [],
                            'email_bcc' => { 'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => [] },
                            'users' => [],
                            'requester_groups' => [],
                            'cc_emails' => {},
                            'email_cc' => { 'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => [] },
                            'cabs' => [],
                            'external_emails' => ['narendran.velmurugan@freshworks.com']
                          }
                        ]
                      },
                      'waiting_event_names' => nil
                    }
                  ],
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def resume_final_iteration_activity
            {
              'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14},
              'timestamp' => 1756962414373,
              'object' => { 'type' => 'ticket', 'id' => 16},
              'account_id' => '10000019',
              'content' => {
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'Workflow ',
                  'changes' => {'85002_0' => {'85002_1756962412_63db1d3d' => 0}},
                  'id' => 12,
                  'properties' => {'current_event_name' => 'Web Request Response'},
                  'iterations_completed' => true,
                  'loop_changes' => [
                    {
                      'loop_info' => {'execution_id' => '85002_1756962412_63db1d3d', 'current_iteration' => 2, 'iteration_end' => true, 'total_iteration' => 3, 'node_label' => 'Iterate on Ticket Multi lookup' },
                      'execution_id' => '85002_1756962412_63db1d3d',
                      'hidden_event_response' => 'Web Request Response',
                      'changes' => {
                        'send_email_to' => [
                          {
                            'agent_groups' => [],
                            'email_bcc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'users' => [],
                            'requester_groups' => [],
                            'cc_emails' => {},
                            'email_cc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'cabs' => [],
                            'external_emails' => ['narendran.velmurugan@freshworks.com']
                          }
                        ]
                      },
                      'waiting_event_names' => nil
                    }
                  ],
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def iteration_after_pause_activity
            {
              'actor' => {'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14},
              'timestamp' => 1756962306221,
              'object' => {'type' => 'ticket', 'id' => 16},
              'account_id' => '10000019',
              'content' => {
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'Workflow ',
                  'changes' => {
                    '85001_0' => {'85001_1756962275_50c4cc0f_0' => 0},
                    '85001_2' => {'85001_1756962283_5249870a_1' => 1},
                    '85001_4' => {'85001_1756962295_1c55e76d_2' => 2},
                    'webrequest' => {'node_name' => 'Fetch list of tickets - Webrequest 2', 'status' => true}
                  },
                  'id' => 12,
                  'properties' => {'current_event_name' => 'Web Request Response', 'waiting_event_names' => ['Web Request Response']},
                  'loop_changes' => [
                    {
                      'loop_info' => {'execution_id' => '85001_1756962275_50c4cc0f_0', 'current_iteration' => 0, 'iteration_start' => true, 'total_iteration' => 3, 'node_label' => 'Iterate on Ticket Multi lookup' },
                      'execution_id' => '85001_1756962275_50c4cc0f_0',
                      'hidden_event_response' => nil,
                      'changes' => {
                        'send_email_to' => [
                          {
                            'agent_groups' => [],
                            'email_bcc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'users' => [],
                            'requester_groups' => [],
                            'cc_emails' => {},
                            'email_cc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'cabs' => [],
                            'external_emails' => ['narendran.velmurugan@freshworks.com']
                          }
                        ],
                      },
                      'waiting_event_names' => nil
                    },
                    {
                      'loop_info' => {'execution_id' => '85001_1756962283_5249870a_1', 'current_iteration' => 1, 'total_iteration' => 3, 'node_label' => 'Iterate on Ticket Multi lookup' },
                      'execution_id' => '85001_1756962283_5249870a_1',
                      'hidden_event_response' => nil,
                      'changes' => {
                        'send_email_to' => [
                          {
                            'agent_groups' => [],
                            'email_bcc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'users' => [],
                            'requester_groups' => [],
                            'cc_emails' => {},
                            'email_cc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'cabs' => [],
                            'external_emails' => ['narendran.velmurugan@freshworks.com']
                          }
                        ]
                      },
                      'waiting_event_names' => nil
                    },
                    {
                      'loop_info' => {'execution_id' => '85001_1756962295_1c55e76d_2', 'current_iteration' => 2, 'iteration_end' => true, 'total_iteration' => 3, 'node_label' => 'Iterate on Ticket Multi lookup' },
                      'execution_id' => '85001_1756962295_1c55e76d_2',
                      'hidden_event_response' => nil,
                      'changes' => {
                        'send_email_to' => [
                          {
                            'agent_groups' => [],
                            'email_bcc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'users' => [],
                            'requester_groups' => [],
                            'cc_emails' => {},
                            'email_cc' => {'agent_groups' => [], 'users' => [], 'requester_groups' => [], 'cc_emails' => {}, 'cabs' => [], 'external_emails' => []},
                            'cabs' => [],
                            'external_emails' => ['narendran.velmurugan@freshworks.com']
                          }
                        ]
                      },
                      'waiting_event_names' => nil
                    }
                  ],
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def iteration_with_subflow_webrequest3
            {
              'actor' => {
                'id' => 0,
                'name' => 'Ticket Workflow',
                'type' => 14
              },
              'timestamp' => 1758530566158,
              'object' => {
                'type' => 'ticket',
                'id' => 112
              },
              'account_id' => '10000019',
              'content' => {
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'workflow - loop - subflow - webrequest',
                  'changes' => {
                    '90001' => { '90001_1758530564_e5e6bde8' => 0 },
                    '85001_0' => {'85001_1758530564_e5e6bde8_0' => 1},
                    'add_note' => [{'private' => 0, 'to_emails' => []}]
                  },
                  'subflow_changes' => [{
                                          'execution_id' => '90001_1758530564_e5e6bde8',
                                          'hidden_event_response' => 'Web Request Response',
                                          'changes' => {
                                            'add_note' => [{'private' => 0, 'to_emails' => []}]
                                          },
                                          'meta' => {'approval_as_leaf' => false},
                                          'waiting_event_names' => nil,
                                          'subflow_info' => {
                                            'workflow_id' => 120,
                                            'workflow_name' => 'subflow has webrequest',
                                            'workspace_id' => 2, 'execution_id' => nil
                                          }
                  }],
                  'id' => 121,
                  'properties' => {
                    'current_event_name' => 'Ticket is updated '
                  },
                  'loop_changes' => [{
                                       'loop_info' => {
                                         'execution_id' => '85001_1758530564_e5e6bde8_0',
                                         'total_iteration' => nil,
                                         'iteration_start' => true,
                                         'iteration_end' => true,
                                         'meta' => {},
                                         'node_label' => 'all user lookup',
                                         'current_iteration' => 0
                                       },
                                       'execution_id' => '85001_1758530564_e5e6bde8_0',
                                       'hidden_event_response' => nil,
                                       'changes' => {
                                         'add_note' => [{'private' => 0, 'to_emails' => []}]
                                       },
                                       'waiting_event_names' => nil
                  }], 'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def iteration_with_subflow_webrequest1
            {
              'actor' => {
                'id' => 0,
                'name' => 'Ticket Workflow',
                'type' => 14
              },
              'timestamp' => 1758573346616,
              'object' => {
                'type' => 'ticket', 'id' => 122
              },
              'account_id' => '10000019',
              'content' => {
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'workflow - loop - subflow - webrequest',
                  'changes' => {
                    'add_note' => [{'private' => 0, 'to_emails' => []}],
                    '85001_0' => {'85001_1758573344_0bd75c5b_0' => 0}
                  },
                  'subflow_changes' => [{
                                          'execution_id' => '90001_1758573342_69fb909c',
                                          'hidden_event_response' => 'Web Request Response',
                                          'changes' => {'add_note' => [{'private' => 0, 'to_emails' => []}]},
                                          'meta' => {'approval_as_leaf' => false},
                                          'waiting_event_names' => nil,
                                          'subflow_info' => {
                                            'workflow_id' => 120,
                                            'workflow_name' => 'subflow has webrequest',
                                            'workspace_id' => 2,
                                            'execution_id' => nil
                                          }
                  }],
                  'id' => 121,
                  'properties' => {
                    'current_event_name' => 'Ticket is updated '
                  },
                  'loop_changes' => [{
                                       'loop_info' => {
                                         'execution_id' => '85001_1758573344_0bd75c5b_0',
                                         'total_iteration' => nil,
                                         'iteration_start' => true,
                                         'iteration_end' => true,
                                         'meta' => {},
                                         'node_label' => 'all user lookup',
                                         'current_iteration' => 0
                                       },
                                       'execution_id' => '85001_1758573344_0bd75c5b_0',
                                       'hidden_event_response' => nil,
                                       'changes' => {
                                         'add_note' => [{'private' => 0, 'to_emails' => []}],
                                         '90001' => {'90001_1758573342_69fb909c' => 0}
                                       },
                                       'waiting_event_names' => nil
                  }],
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end

          def iteration_with_subflowcase2
            {
              'actor' => {
                'id' => 0,
                'name' => 'Ticket Workflow',
                'type' => 14
              },
              'timestamp' => 1759213514800,
              'object' => {'type' => 'ticket', 'id' => 215},
              'account_id' => '10000019',
              'content' => {
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'workflow loop issue 2',
                  'changes' => {
                    'add_note' => [{'private' => 0, 'to_emails' => []}],
                    '85001_0' => {'85001_1759213501_ac45370d_0' => 1},
                    '85001_1' => {'85001_1759213503_9ce402b8_1' => 2},
                    '85002_0' => {'85002_1759213507_362d369f_0' => 3}
                  },
                  'subflow_changes' => [
                    {
                      'execution_id' => '90001_1759213509_36b50ba1',
                      'hidden_event_response' => nil,
                      'changes' => {
                        'webrequest' => {'node_name' => 'fetch tickets', 'status' => true}
                      },
                      'meta' => {'approval_as_leaf' => false},
                      'waiting_event_names' => ['Web Request Response'],
                      'subflow_info' => {
                        'workflow_id' => 217,
                        'workflow_name' => 'subflow - web - action - web',
                        'workspace_id' => 2,
                        'execution_id' => '90001_1759213509_36b50ba1'
                      }
                    }
                  ],
                  'id' => 222,
                  'properties' => {'current_event_name' => 'Ticket is updated '},
                  'loop_changes' => [
                    {
                      'loop_info' => {
                        'execution_id' => '85001_1759213501_ac45370d_0',
                        'total_iteration' => 2,
                        'iteration_start' => true,
                        'meta' => {},
                        'node_label' => 'all user lkp',
                        'current_iteration' => 0
                      },
                      'execution_id' => '85001_1759213501_ac45370d_0',
                      'hidden_event_response' => nil,
                      'changes' => {
                        'add_note' => [{'private' => 0, 'to_emails' => []}]
                      },
                      'waiting_event_names' => nil
                    },
                    {
                      'loop_info' => {
                        'execution_id' => '85001_1759213503_9ce402b8_1',
                        'total_iteration' => 2,
                        'iteration_end' => true,
                        'meta' => {},
                        'node_label' => 'all user lkp',
                        'current_iteration' => 1
                      },
                      'execution_id' => '85001_1759213503_9ce402b8_1',
                      'hidden_event_response' => nil,
                      'changes' => {'add_note' => [{'private' => 0, 'to_emails' => []}]},
                      'waiting_event_names' => nil
                    },
                    {
                      'loop_info' => {
                        'execution_id' => '85002_1759213507_362d369f_0',
                        'iteration_start' => true,
                        'total_iteration' => 2,
                        'meta' => {
                          'subflow' => {'waiting_event_names' => ['Web Request Response']}
                        },
                        'node_label' => 'multi dep', 'current_iteration' => 0
                      },
                      'execution_id' => '85002_1759213507_362d369f_0',
                      'hidden_event_response' => nil,
                      'changes' => {
                        '90001' => {
                          '90001_1759213509_36b50ba1' => 0
                        }
                      },
                      'waiting_event_names' => nil
                    }
                  ],
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          end
        end
      end
    end
  end
end
