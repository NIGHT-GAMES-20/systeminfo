use crate::types::*;
use std::collections::HashMap;
use std::fs;
use std::path::Path;
use std::time::Instant;

pub fn read_sys_file(interface: &str, file: &str) -> String {
    let path = format!("/sys/class/net/{}/{}", interface, file);
    fs::read_to_string(path)
        .map(|s| s.trim().to_string())
        .unwrap_or_else(|_| "0".to_string())
}

pub struct NetTracker {
    prev_stats: HashMap<String, (u64, u64)>,
    last_poll: Option<Instant>,
}

impl NetTracker {
    pub fn new() -> Self {
        Self {
            prev_stats: HashMap::new(),
            last_poll: None,
        }
    }

    pub fn collect(&mut self) -> Vec<NetworkInterfaceInfo> {
        let sys_net = Path::new("/sys/class/net");
        let now = Instant::now();
        let elapsed = self
            .last_poll
            .map(|t| now.duration_since(t).as_secs_f64())
            .unwrap_or(0.0);

        let mut network_interfaces = Vec::new();
        let mut current_stats = HashMap::new();

        if let Ok(entries) = fs::read_dir(sys_net) {
            for entry in entries.flatten() {
                let iface_name = match entry.file_name().into_string() {
                    Ok(name) => name,
                    Err(_) => continue,
                };

                let tx_bytes: u64 = read_sys_file(&iface_name, "statistics/tx_bytes")
                    .trim()
                    .parse()
                    .unwrap_or(0);
                let rx_bytes: u64 = read_sys_file(&iface_name, "statistics/rx_bytes")
                    .trim()
                    .parse()
                    .unwrap_or(0);

                let mut speed = read_sys_file(&iface_name, "speed").trim().to_string();
                if speed.is_empty() || speed == "0" || speed.contains('-') {
                    speed = "N/A (Virtual/Down)".to_string();
                }

                // Calculate live rate if we have a previous sample
                let (tx_rate, rx_rate) = if elapsed > 0.0 {
                    if let Some(&(prev_tx, prev_rx)) = self.prev_stats.get(&iface_name) {
                        let tx_delta = tx_bytes.saturating_sub(prev_tx);
                        let rx_delta = rx_bytes.saturating_sub(prev_rx);
                        (tx_delta as f64 / elapsed, rx_delta as f64 / elapsed)
                    } else {
                        (0.0, 0.0)
                    }
                } else {
                    (0.0, 0.0)
                };

                current_stats.insert(iface_name.clone(), (tx_bytes, rx_bytes));

                network_interfaces.push(NetworkInterfaceInfo {
                    name: iface_name,
                    tx_bytes,
                    rx_bytes,
                    tx_bytes_per_sec: tx_rate,
                    rx_bytes_per_sec: rx_rate,
                    speed_mbps: speed,
                });
            }
        }

        self.prev_stats = current_stats;
        self.last_poll = Some(now);
        network_interfaces
    }
}
