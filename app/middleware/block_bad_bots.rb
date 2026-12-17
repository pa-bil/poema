require 'resolv'

class BlockBadBots
  BAD_BOTS = [
    "semrushbot", "petalbot", "dataforseobot", "blexbot", 
    "seranking", "seokicks", "yandex", "river.ai",
    "meta-externalagent", "facebookexternalhit"
  ].freeze
  
  BAD_IPS = [
    '216.244.66.226', '136.243.228.177', '136.243.220.210',
    '80.241.219.114', '31.220.89.45', '80.241.221.60', '80.241.221.88',
    '144.76.151.45', '142.132.135.121', '185.177.72.69',
    '37.31.31.153', '91.240.136.228', '147.90.214.52',
    '3.41.219.9', '213.209.159.133', '45.115.26.203', '37.27.130.10', '81.167.26.57'
  ].freeze

  # Blokada całych podsieci (wycina tysiące adresów naraz)
  BAD_PREFIXES = [
    '57.141.20.',  # Cały klaster Meta / Facebook (5.5 GB ruchu)
    '74.7.',       # Cała sieć amerykańskiego scrapera (ponad 900 MB)
    '216.73.'      # Cała druga sieć amerykańskiego scrapera (ponad 280 MB)
  ].freeze

  BAD_HOSTNAMES = ["contaboserver.net", "googleusercontent.com"].freeze

  def initialize(app)
    @app = app
  end
  
  def call(env)
    user_agent = (env['HTTP_USER_AGENT'] || "").downcase
    
    forwarded_for = env['HTTP_X_FORWARDED_FOR'].to_s.split(',').first.to_s.strip
    client_ip = forwarded_for.empty? ? env['REMOTE_ADDR'].to_s : forwarded_for

    # 1. Bezpiecznik dla Internet Archive
    if user_agent.include?("ia_archiver") || user_agent.include?("archive.org")
      return @app.call(env)
    end

    # 2. Blokada po nazwie bota
    if BAD_BOTS.any? { |bot| user_agent.include?(bot) }
      return [403, { 'Content-Type' => 'text/plain' }, ['Access Denied']]
    end

    # 3. Blokada pojedynczych IP oraz całych podsieci (57.141.20.*, 74.7.*, 216.73.*)
    if BAD_IPS.include?(client_ip) || BAD_PREFIXES.any? { |prefix| client_ip.start_with?(prefix) }
      return [403, { 'Content-Type' => 'text/plain' }, ['Access Denied']]
    end

    # 4. Blokada Reverse DNS
    begin
      hostname = Resolv.getname(client_ip).downcase
      if BAD_HOSTNAMES.any? { |bad_host| hostname.include?(bad_host) }
        return [403, { 'Content-Type' => 'text/plain' }, ['Access Denied (Blocked Network)']]
      end
    rescue StandardError
    end

    @app.call(env)
  end
end
