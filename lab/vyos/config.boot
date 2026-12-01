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
        /* Identique aux liens containerlab (mtu: 1500 dans ctf.clab.yml) */
        mtu 1500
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
                /* users -> dmz : load balancer (HTTP/HTTPS) */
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
                        address 10.10.100.30
                        port 80,443
                    }
                }
                /* users -> dmz : SSH du bastion */
                rule 110 {
                    action accept
                    inbound-interface {
                        name eth1.10
                    }
                    outbound-interface {
                        name eth1.100
                    }
                    protocol tcp
                    destination {
                        address 10.10.100.20
                        port 22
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
                /* dmz -> admin : HAProxy vers Grafana */
                rule 210 {
                    action accept
                    inbound-interface {
                        name eth1.100
                    }
                    outbound-interface {
                        name eth1.20
                    }
                    protocol tcp
                    source {
                        address 10.10.100.30
                    }
                    destination {
                        address 10.10.20.10
                        port 3000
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
    /* containerlab ouvre son CLI par "docker exec ... su - admin" : compte */
    /* indispensable. Aucun service ssh, il n'est donc pas joignable en reseau. */
    login {
        user admin {
            authentication {
                plaintext-password "bvwX9uO59HGrmNafroB9D1QC"
            }
        }
    }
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
