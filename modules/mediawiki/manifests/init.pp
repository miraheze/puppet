# === Class mediawiki
class mediawiki {
    include mediawiki::favicons
    include mediawiki::logging
    include mediawiki::monitoring
    include mediawiki::nginx
    include mediawiki::packages
    include mediawiki::php

    if lookup(mediawiki::use_staging) {
        include mediawiki::deploy
    } else {
        include mediawiki::rsync
    }

    include mediawiki::multiversion

    if lookup(mediawiki::use_shellbox) {
        include mediawiki::shellbox
    }

    class { 'role::prometheus::statsd_exporter':
        relay_address     => '',
        timer_type        => 'histogram',
        histogram_buckets => lookup('role::prometheus::statsd_exporter::histogram_buckets', { 'default_value' => [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10, 30, 60] }),
    }

    users::user { 'mwdeploy':
        ensure   => present,
        uid      => 40,
        gid      => 33,
        system   => true,
        homedir  => '/var/lib/mwbuild',
        shell    => '/bin/bash',
        before   => Service['nginx'],
        ssh_keys => [
                'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFEak8evb6DAVAeYTl8Gyg0uCrcMAfPt9CUm++4NO8fb MediaWikiDeploy',
        ],
    }

    git::clone { '3d2png':
        ensure             => 'latest',
        directory          => '/srv/3d2png',
        origin             => 'https://github.com/miraheze/3d2png-deploy',
        branch             => 'main',
        owner              => 'mwdeploy',
        group              => 'www-data',
        mode               => '0744',
        recurse_submodules => true,
        require            => Package['libjpeg-dev'],
    }

    file { '/usr/share/GeoIP':
        ensure => directory,
    }

    file { '/usr/share/GeoIP/GeoLite2-Country.mmdb':
        ensure  => present,
        source  => 'puppet:///private/geoip/GeoLite2-Country.mmdb',
        mode    => '0444',
        require => File['/usr/share/GeoIP']
    }

    file { '/usr/share/GeoIP/GeoLite2-City.mmdb':
        ensure  => present,
        source  => 'puppet:///private/geoip/GeoLite2-City.mmdb',
        mode    => '0444',
        require => File['/usr/share/GeoIP']
    }

    file { '/usr/share/GeoIP/GeoLite2-ASN.mmdb':
        ensure  => present,
        source  => 'puppet:///private/geoip/GeoLite2-ASN.mmdb',
        mode    => '0444',
        require => File['/usr/share/GeoIP']
    }

    file { '/etc/polkit-1/rules.d/90-mediawiki-shellbox.rules':
        ensure => present,
        source => 'puppet:///modules/mediawiki/polkit/90-mediawiki-shellbox.rules',
    }

    file { [
        '/srv/mediawiki',
        '/srv/mediawiki/config',
    ]:
        ensure => 'directory',
        owner  => 'mwdeploy',
        group  => 'www-data',
        mode   => '0744',
    }
    file { [
        '/srv/mediawiki/cache',
        '/srv/mediawiki/stopforumspam',
    ]:
        ensure => 'directory',
        owner  => 'mwdeploy',
        group  => 'www-data',
        mode   => '0774',
    }

    file { '/srv/mediawiki/favicon.php':
        ensure  => 'present',
        source  => 'puppet:///modules/mediawiki/favicon.php',
        require => File['/srv/mediawiki'],
    }

    file { '/srv/mediawiki/touch.php':
        ensure  => 'present',
        source  => 'puppet:///modules/mediawiki/touch.php',
        require => File['/srv/mediawiki'],
    }

    file { '/srv/mediawiki/healthcheck.php':
        ensure  => 'present',
        source  => 'puppet:///modules/mediawiki/healthcheck.php',
        require => File['/srv/mediawiki'],
    }

    file { '/srv/mediawiki/sitemap.php':
        ensure  => 'present',
        source  => 'puppet:///modules/mediawiki/sitemap.php',
        require => File['/srv/mediawiki'],
    }

    if ( lookup('role::mediawiki::is_beta', {'default_value' => false}) ) {
        $wikiadmin_password       = lookup('passwords::mediawiki::wikiadmin_beta')
        $mediawiki_password       = lookup('passwords::mediawiki::mediawiki_beta')
        $bucketuser_password      = lookup('passwords::mediawiki::bucketuser_beta')
    } else {
        $wikiadmin_password       = lookup('passwords::mediawiki::wikiadmin')
        $mediawiki_password       = lookup('passwords::mediawiki::mediawiki')
        $bucketuser_password      = lookup('passwords::mediawiki::bucketuser')
    }
    $redis_password               = lookup('passwords::redis::master')
    $mediawiki_upgradekey         = lookup('passwords::mediawiki::upgradekey')
    $mediawiki_secretkey          = lookup('passwords::mediawiki::secretkey')
    $hcaptcha_secretkey           = lookup('passwords::hcaptcha::secretkey')
    $shellbox_secretkey           = lookup('passwords::shellbox::secretkey')
    $matomotoken                  = lookup('passwords::mediawiki::matomotoken')
    $cloudflare_apikey            = lookup('passwords::mediawiki::cloudflare_requestcustomdomain_apikey')
    $cloudflare_zoneid            = lookup('cloudflare::zone_id')
    $ldap_password                = lookup('passwords::mediawiki::ldap_password')
    $discord_experimental_webhook = lookup('mediawiki::discord_experimental_webhook')
    $global_discord_webhook_url   = lookup('mediawiki::global_discord_webhook_url')
    $swift_password               = lookup('mediawiki::swift_password')
    $swift_temp_url_key           = lookup('mediawiki::swift_temp_url_key')
    $reports_write_key            = lookup('reports::reports_write_key')
    $google_translate_apikey_meta = lookup('passwords::mediawiki::google_translate_apikey_meta')
    $mediamoderation_apikey       = lookup('passwords::mediawiki::mediamoderation_apikey')
    $openai_apikey                = lookup('mediawiki::openai_apikey')
    $openai_instructions          = lookup('mediawiki::openai_instructions')
    $turnstile_sitekey            = lookup('mediawiki::turnstile_sitekey')
    $turnstile_secretkey          = lookup('mediawiki::turnstile_secretkey')
    $speedscope_log_token         = lookup('speedscope::log_token')

    file { '/srv/mediawiki/config/PrivateSettings.php':
        ensure  => 'present',
        owner   => 'root',
        group   => 'www-data',
        mode    => '0440',
        content => inline_epp(file('/etc/puppetlabs/puppet/private/templates/mediawiki/PrivateSettings.php.epp'), {
            'bucketuser_password'           => $bucketuser_password,
            'cloudflare_apikey'             => $cloudflare_apikey,
            'cloudflare_zoneid'             => $cloudflare_zoneid,
            'discord_experimental_webhook'  => $discord_experimental_webhook,
            'global_discord_webhook_url'    => $global_discord_webhook_url,
            'google_translate_apikey_meta'  => $google_translate_apikey_meta,
            'hcaptcha_secretkey'            => $hcaptcha_secretkey,
            'ldap_password'                 => $ldap_password,
            'matomotoken'                   => $matomotoken,
            'mediamoderation_apikey'        => $mediamoderation_apikey,
            'mediawiki_password'            => $mediawiki_password,
            'mediawiki_secretkey'           => $mediawiki_secretkey,
            'mediawiki_upgradekey'          => $mediawiki_upgradekey,
            'openai_apikey'                 => $openai_apikey,
            'openai_instructions'           => $openai_instructions,
            'redis_password'                => $redis_password,
            'reports_write_key'             => $reports_write_key,
            'shellbox_secretkey'            => $shellbox_secretkey,
            'speedscope_log_token'          => $speedscope_log_token,
            'swift_password'                => $swift_password,
            'swift_temp_url_key'            => $swift_temp_url_key,
            'turnstile_secretkey'           => $turnstile_secretkey,
            'turnstile_sitekey'             => $turnstile_sitekey,
            'wikiadmin_password'            => $wikiadmin_password,
        }),
        require => File['/srv/mediawiki/config'],
    }

    file { '/usr/local/bin/fileLockScript.sh':
        ensure => 'present',
        mode   => '0755',
        source => 'puppet:///modules/mediawiki/bin/fileLockScript.sh',
    }

    file { '/usr/local/bin/foreachwikiindblist':
        ensure => 'present',
        mode   => '0755',
        source => 'puppet:///modules/mediawiki/bin/foreachwikiindblist',
    }

    file { '/usr/local/bin/getMWVersion':
        ensure => 'present',
        mode   => '0755',
        source => 'puppet:///modules/mediawiki/bin/getMWVersion.php',
    }

    file { '/usr/local/bin/getMWVersions':
        ensure => 'present',
        mode   => '0755',
        source => 'puppet:///modules/mediawiki/bin/getMWVersions.php',
    }

    file { '/usr/local/bin/mwscript':
        ensure => 'present',
        mode   => '0755',
        source => 'puppet:///modules/mediawiki/bin/mwscript.py',
    }

    $cookbooks = ['check-read-only', 'cleanup-old-mediawiki']
    $cookbooks.each |$cookbook| {
        file {"/usr/local/bin/${cookbook}":
            ensure => 'present',
            mode   => '0755',
            source => "puppet:///modules/mediawiki/cookbooks/${cookbook}.py",
        }
    }

    $shells = ['sql', 'mweval', 'shell', 'sugit', 'suwd']
    $shells.each |$shell| {
        file {"/usr/local/bin/${shell}":
            ensure => 'present',
            mode   => '0755',
            source => "puppet:///modules/mediawiki/bin/${shell}.sh",
        }
    }

    file { '/srv/mediawiki/config/OAuth2.key':
        ensure  => 'present',
        owner   => 'root',
        group   => 'www-data',
        mode    => '0550',
        source  => 'puppet:///private/mediawiki/OAuth2.key',
        require => File['/srv/mediawiki/config'],
    }

    file { '/srv/mediawiki/stopforumspam/listed_ip_90_ipv46_all.txt':
        ensure    => present,
        mode      => '0755',
        source    => 'puppet:///private/mediawiki/listed_ip_90_ipv46_all.txt',
        show_diff => false,
        require   => File['/srv/mediawiki/stopforumspam'],
    }

    sudo::user { 'www-data_sudo_itself':
        user       => 'www-data',
        privileges => [
            'ALL = (www-data) NOPASSWD: ALL',
        ],
    }

    file { '/etc/swift-env.sh':
        ensure  => 'present',
        owner   => 'root',
        group   => 'www-data',
        mode    => '0550',
        content => epp('mediawiki/swift-env.sh.epp', { 'swift_password' => $swift_password }),
    }

    file { '/tmp/magick-tmp':
        ensure => directory,
        owner  => 'www-data',
        group  => 'root',
        mode   => '0755',
    }

    # Recursively delete from /tmp any files that haven't been accessed
    # or modified in the last week.
    tidy { '/tmp':
        age       => '1w',
        backup    => false,
        recurse   => true,
        rmdirs    => true,
        max_files => 3000,
    }

    tidy { '/tmp/magick-tmp':
        matches => [ '*.png', 'EasyTimeline.*', 'gs_*', 'localcopy_*', 'magick-*', 'transform_*', 'vips-*.v' ],
        age     => '15m',
        type    => 'ctime',
        backup  => false,
        recurse => 1,
    }

    file { '/srv/python':
        ensure => directory,
        owner  => 'mwdeploy',
        group  => 'www-data',
        mode   => '0754',
    }
    exec { 'create python venv':
        command     => '/usr/bin/python3 -m venv /srv/python/env && /srv/python/env/bin/pip3 install Miraheze-PyUtils',
        require     => [Package['python3'], File['/srv/python']],
        cwd         => '/srv',
        user        => 'mwdeploy',
        onlyif      => 'test ! -d /srv/python/env',
        path        => '/bin:/usr/bin',
        environment => [
            'HTTP_PROXY=http://bastion.fsslc.wtnet:8080',
            'HTTPS_PROXY=http://bastion.fsslc.wtnet:8080',
        ],
    }
}
