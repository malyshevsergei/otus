base:
  # Apply common state to every minion
  '*':
    - common

  # Apply nginx to minions in the 'web' group (grain role:web)
  'role:web':
    - match: grain
    - nginx

  # Apply iptables to every minion
  '*':
    - iptables
