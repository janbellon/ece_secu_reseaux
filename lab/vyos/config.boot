/* Routeur sur un baton : eth1 porte les trois VLANs, eth0 = mgmt (sortie NAT). */
/* Syntaxe VyOS 1.5. */

interfaces {
    ethernet eth0 {
        /* Meme adresse que mgmt-ipv4 dans ctf.clab.yml */
        address 172.30.0.254/24
        description "mgmt / wan"
    }
    ethernet eth1 {
        description "trunk vers OVS"
        vif 10 {
            address 10.10.10.1/24
            description "users"
        }
        vif 20 {
            address 10.10.20.1/24
            description "admin"
        }
        vif 100 {
            address 10.10.100.1/24
            description "dmz"
        }
    }
    loopback lo {
    }
}

protocols {
    static {
        route 0.0.0.0/0 {
            next-hop 172.30.0.1 {
            }
        }
    }
}

nat {
    source {
        rule 100 {
            outbound-interface {
                name eth0
            }
            source {
                address 10.10.0.0/16
            }
            translation {
                address masquerade
            }
        }
    }
}

firewall {
    ipv4 {
        forward {
            filter {
                default-action drop
                rule 10 {
                    action accept
                    state established
                    state related
                }
                /* users -> dmz : web et SSH du bastion */
                rule 100 {
                    action accept
                    inbound-interface {
                        name eth1.10
                    }
                    outbound-interface {
                        name eth1.100
                    }
                    protocol tcp
                    destination {
                        port 22,80,443
                    }
                }
                /* dmz -> admin : syslog vers Alloy uniquement */
                rule 200 {
                    action accept
                    inbound-interface {
                        name eth1.100
                    }
                    outbound-interface {
                        name eth1.20
                    }
                    protocol tcp_udp
                    destination {
                        address 10.10.20.13
                        port 1514
                    }
                }
                rule 300 {
                    action accept
                    inbound-interface {
                        name eth1.20
                    }
                }
                /* Journalise les rejets (exploites par Grafana) */
                rule 900 {
                    action drop
                    log
                }
            }
        }
    }
}

system {
    host-name vyos-gw
    syslog {
        remote 10.10.20.13 {
            facility all {
                level info
            }
            port 1514
            protocol udp
        }
    }
}
