// Copyright lowRISC contributors (OpenTitan project).
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

class keymgr_dpe_env extends cip_base_env #(
    .CFG_T              (keymgr_dpe_env_cfg),
    .COV_T              (keymgr_dpe_env_cov),
    .VIRTUAL_SEQUENCER_T(keymgr_dpe_virtual_sequencer),
    .SCOREBOARD_T       (keymgr_dpe_scoreboard)
  );
  `uvm_component_utils(keymgr_dpe_env)

  // Derive the child key by Key Derivation Function (KDF) in KMAC HW.
  kmac_app_device_agent m_kmac_agent;

  // Derive the child key by HMAC-based Key Derivation Function (HKDF) in OTBN firmware.
  kmac_app_device_agent m_otbn_agent;

  // Drive the HW inputs and monitor them along with sideload output keys.
  keymgr_dpe_agent      m_agent;

  extern function new(string name, uvm_component parent);
  extern function void build_phase(uvm_phase phase);
  extern function void connect_phase(uvm_phase phase);
endclass

function keymgr_dpe_env::new (string name, uvm_component parent);
  super.new(name, parent);
endfunction

function void keymgr_dpe_env::build_phase(uvm_phase phase);
  super.build_phase(phase);

  // Create the agents.
  m_kmac_agent = kmac_app_device_agent::type_id::create("m_kmac_agent", this);
  m_otbn_agent = kmac_app_device_agent::type_id::create("m_otbn_agent", this);
  m_agent      = keymgr_dpe_agent::type_id::create("m_agent", this);

  // Set the config objects created by keymgr_dpe_env_cfg::new().
  uvm_config_db#(kmac_app_agent_cfg)::set(this, "m_kmac_agent", "cfg", cfg.m_kmac_agent_cfg);
  uvm_config_db#(kmac_app_agent_cfg)::set(this, "m_otbn_agent", "cfg", cfg.m_otbn_agent_cfg);
  uvm_config_db#(keymgr_dpe_agent_cfg)::set(this, "m_agent", "cfg", cfg.m_agent_cfg);

  cfg.m_kmac_agent_cfg.en_cov = cfg.en_cov;
  cfg.m_otbn_agent_cfg.en_cov = cfg.en_cov;
  if (!uvm_config_db#(keymgr_dpe_vif)::get(this, "", "keymgr_dpe_vif", cfg.keymgr_dpe_vif)) begin
    `uvm_fatal(`gfn, "failed to get keymgr_dpe_vif from uvm_config_db")
  end
  cfg.scb = scoreboard;
  if (!uvm_config_db#(virtual keymgr_dpe_ctrl_if)::get(this, "", "keymgr_dpe_ctrl_vif",
                                                       cfg.keymgr_dpe_ctrl_vif)) begin
    `uvm_fatal(get_full_name(), "Could not get keymgr_dpe_ctrl_vif from uvm_config_db.")
  end

  // For vertical reuse, the interfaces that carry the request / response ports should live in the
  // top-level interface wrapper (keymgr_dpe_if). tb.sv now only sets keymgr_dpe_if in the config
  // DB; the environment gets it and sets the vif of each agent from there. This makes it easy to
  // instantiate this environment in a chip-level environment and reuse the block-level
  // scoreboard. For vertical reuse, set the agents' interface handles here in the environment,
  // taking them from the top-level interface (keymgr_dpe_if) instead of from tb.sv.
  //
  // Set the interface handle for KMAC and OTBN device agents.
  cfg.m_kmac_agent_cfg.vif = cfg.keymgr_dpe_vif.u_kmac_app_if;
  cfg.m_otbn_agent_cfg.vif = cfg.keymgr_dpe_vif.u_otbn_app_if;

  // Set the maximum number of ROM digests for the agent.
  uvm_config_db#(int unsigned)::set(this, "m_agent", "max_rom_digests", NUM_ROM_DIGESTS);
endfunction

function void keymgr_dpe_env::connect_phase(uvm_phase phase);
  super.connect_phase(phase);
  m_kmac_agent.monitor.m_req_packet_analysis_port.connect(scoreboard.m_kmac_req_imp);
  m_kmac_agent.monitor.analysis_port.connect(scoreboard.m_kmac_txn_imp);
endfunction
