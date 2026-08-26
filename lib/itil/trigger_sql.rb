module Itil::TriggerSql

def self.sql_for_populating_task_display_id()
    'create trigger add_task_display_id before insert on itil_tasks for each row
      begin
       declare max_dis_id integer;
       if new.display_id is null then
        select max(display_id) into  max_dis_id from itil_tasks where account_id = new.account_id;
        if max_dis_id is null then
            set new.display_id = 1;
        else
            set new.display_id = max_dis_id + 1;
        end if;
       end if;
      end;'
  end

  def self.sql_for_populating_cmdb_ci_type_ref_id()
    'create trigger add_cmdb_ci_type_ref_id before insert on cmdb_ci_types for each row
      begin
       declare max_ref_id integer;
       if new.ref_id is null then
        select max(ref_id) into  max_ref_id from cmdb_ci_types where account_id = new.account_id;
        if max_ref_id is null then
          set max_ref_id = 100;
        end if;
        set new.ref_id = max_ref_id + 1;
       end if;
      end;'
  end

  def self.sql_for_populating_ci_display_id()
    'create trigger add_ci_display_id before insert on cmdb_config_items for each row
      begin
       declare ci_dis_id integer;
       declare max_dis_id integer;
       if new.display_id is null then
        select max(display_id) into  max_dis_id from cmdb_config_items where account_id = new.account_id;
        select ci_display_id into  ci_dis_id from accounts where id = new.account_id;
        if max_dis_id is null then
            set max_dis_id = 1;
        else
            set max_dis_id = max_dis_id + 1;
        end if;
        if ci_dis_id > max_dis_id then
         set new.display_id = ci_dis_id;
        else
         set new.display_id = max_dis_id;
        end if;
       end if;
      end;'
  end

  def self.sql_for_populating_problem_display_id()
    'create trigger add_problem_display_id before insert on itil_problems for each row
      begin
       declare problem_dis_id integer;
       declare max_dis_id integer;
       if new.display_id is null then
        select max(display_id) into  max_dis_id from itil_problems where account_id = new.account_id;
        select problem_display_id into  problem_dis_id from accounts where id = new.account_id;
        if max_dis_id is null then
            set max_dis_id = 1;
        else
            set max_dis_id = max_dis_id + 1;
        end if;
        if problem_dis_id > max_dis_id then
         set new.display_id = problem_dis_id;
        else
         set new.display_id = max_dis_id;
        end if;
       end if;
      end;'
  end

  def self.sql_for_populating_change_display_id()
    'create trigger add_change_display_id before insert on itil_changes for each row
      begin
       declare change_dis_id integer;
       declare max_dis_id integer;
       if new.display_id is null then
        select max(display_id) into  max_dis_id from itil_changes where account_id = new.account_id;
        select change_display_id into  change_dis_id from accounts where id = new.account_id;
        if max_dis_id is null then
            set max_dis_id = 1;
        else
            set max_dis_id = max_dis_id + 1;
        end if;
        if change_dis_id > max_dis_id then
         set new.display_id = change_dis_id;
        else
         set new.display_id = max_dis_id;
        end if;
       end if;
      end;'
  end

  def self.sql_for_populating_release_display_id
    'create trigger add_release_display_id before insert on itil_releases for each row
      begin
       declare release_dis_id integer;
       declare max_dis_id integer;
       if new.display_id is null then
        select max(display_id) into  max_dis_id from itil_releases where account_id = new.account_id;
        select release_display_id into  release_dis_id from accounts where id = new.account_id;
        if max_dis_id is null then
            set max_dis_id = 1;
        else
            set max_dis_id = max_dis_id + 1;
        end if;
        if release_dis_id > max_dis_id then
         set new.display_id = release_dis_id;
        else
         set new.display_id = max_dis_id;
        end if;
       end if;
      end;'
  end

  def self.sql_for_populating_itil_status_id()
    'create trigger add_itil_custom_status_id before insert on itil_statuses for each row 
      begin
       declare max_status_id integer;
       if new.status_id is null then
        select max(status_id) into  max_status_id from itil_statuses where account_id = new.account_id and custom_field_id = new.custom_field_id;
        if max_status_id is null then
          set max_status_id = 1;
        end if;
        set new.status_id = max_status_id + 1; 
       end if;
      end;'
  end
  
  def self.sql_for_populating_cmdb_ci_type_field_values_state_id()
    'create trigger add_cmdb_ci_type_field_values_state_id before insert on cmdb_ci_type_field_values for each row
    begin
      declare max_state_id integer;
      if new.state_id is null then
        select max(state_id) into  max_state_id from cmdb_ci_type_field_values where account_id = new.account_id and ci_type_field_id = new.ci_type_field_id;
        if max_state_id is null then
          set max_state_id = 1;
        end if;
        set new.state_id = max_state_id + 1; 
       end if;
      end;'
  end

  def self.sql_for_populating_catalog_item_display_id()
    'create trigger add_catalog_item_display_id before insert on catalog_items for each row
      begin
       declare max_dis_id integer;
       if new.display_id is null then
        select max(display_id) into max_dis_id from catalog_items where account_id = new.account_id;
        if max_dis_id is null then
            set max_dis_id = 1;
        else
            set max_dis_id = max_dis_id + 1;
        end if;
        set new.display_id = max_dis_id;
       end if;
      end;'
  end

  def self.sql_for_populating_cmdb_contract_display_id()
    'create trigger add_cmdb_contract_display_id before insert on cmdb_contracts for each row
      begin
       declare max_dis_id integer;
       if new.display_id is null then
        select max(display_id) into max_dis_id from cmdb_contracts where account_id = new.account_id;
        if max_dis_id is null then
          set max_dis_id = 1;
        else
          set max_dis_id = max_dis_id + 1;
        end if;
        set new.display_id = max_dis_id;
       end if;
      end;'
  end

  def self.sql_for_populating_project_display_id()
    'create trigger add_project_display_id before insert on projects for each row
      begin
       declare max_dis_id integer;
       if new.display_id is null then
        select max(display_id) into max_dis_id from projects where account_id = new.account_id;
        if max_dis_id is null then
          set max_dis_id = 1;
        else
          set max_dis_id = max_dis_id + 1;
        end if;
        set new.display_id = max_dis_id;
       end if;
      end;'
  end

  def self.sql_for_populating_cmdb_contract_types_contract_type_id()
    'create trigger add_cmdb_contract_types_contract_type_id before insert on cmdb_contract_types for each row
      begin
        declare max_cntr_type_id integer;
        if new.contract_type_id is null then
          select max(contract_type_id) into max_cntr_type_id from cmdb_contract_types where account_id = new.account_id;
          if (max_cntr_type_id is null OR max_cntr_type_id <= 100) then
            set max_cntr_type_id = 101;
          else
            set max_cntr_type_id = max_cntr_type_id + 1;
          end if;
          set new.contract_type_id = max_cntr_type_id;
        end if;
      end;'
  end

  def self.sql_for_populating_onboarding_requests_display_id()
    'create trigger add_onboarding_requests_display_id before insert on onboarding_requests for each row
      begin
        declare max_dis_id integer;
        if new.display_id is null then
          select max(display_id) into max_dis_id from onboarding_requests where account_id = new.account_id;
          if max_dis_id is null then
            set max_dis_id = 1;
          else
            set max_dis_id = max_dis_id + 1;
          end if;
          set new.display_id = max_dis_id;
        end if;
      end;'
  end

  def self.sql_for_populating_offboarding_requests_display_id()
    'create trigger add_offboarding_requests_display_id before insert on offboarding_requests for each row
      begin
        declare max_dis_id integer;
        if new.display_id is null then
          select max(display_id) into max_dis_id from offboarding_requests where account_id = new.account_id;
          if max_dis_id is null then
            set max_dis_id = 1;
          else
            set max_dis_id = max_dis_id + 1;
          end if;
          set new.display_id = max_dis_id;
        end if;
      end;'
  end

  def self.sql_for_populating_entities_display_id
    'create trigger add_entities_display_id before insert on entities for each row
      begin
        declare max_dis_id integer;
        if new.display_id is null then
          select max(display_id) into max_dis_id from entities where account_id = new.account_id;
          if max_dis_id is null then
            set max_dis_id = 1;
          else
            set max_dis_id = max_dis_id + 1;
          end if;
          set new.display_id = max_dis_id;
        end if;
      end;'
  end

  def self.sql_for_populating_itil_choice_id()
     'create trigger add_itil_field_choice_id before insert on itil_field_choices for each row
      begin
      declare max_choice_id integer;
        if new.choice_id is null then
          select max(choice_id) into  max_choice_id from itil_field_choices where field_type = new.field_type and account_id=new.account_id;
          if (max_choice_id is null) or (max_choice_id < 1000) then
           set max_choice_id = 1000;
          end if;
          set new.choice_id = max_choice_id + 1;
        end if;
      end;'
  end
end
