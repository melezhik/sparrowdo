set -e

echo "start bootstrap"

rakudo_linux_version=$1
rakudo_linux_tarball=https://rakudo.org/dl/rakudo/$rakudo_linux_version.tar.gz
rakudo_linux_install_prefix=$2

install_rakupp()
{
  start=$SECONDS
  mkdir -p /opt/rakupp/bin
  export PATH=/opt/rakupp/bin:/opt/rakupp/share/rakupp/site/bin:$PATH

  #rakupp upgrade || \
  #curl -fsSL https://raku.online/install.sh | \
  #sh -s -- --raku-alias --no-path --yes --dir /opt/rakupp > /dev/null

  # HEADS UP - this is temporary soliltion till this
  # https://github.com/ash/rakupp/issues/363
  # is released
  # removed following 2 lines once it's done
  # and uncomment 3 previous lines

  wget -O /opt/rakupp/bin/rakupp http://178.208.82.106/rakupp/x68_64/5.12.0-280-g8e9cdb40
  chmod a+x /opt/rakupp/bin/rakupp && cp /opt/rakupp/bin/rakupp /opt/rakupp/bin/raku

  rakupp --info
  rakupp install  --to=site --no-test --quiet File::Directory::Tree
  rakupp install  --to=site --no-test --quiet Sparrow6
  rakupp install  --to=site --no-test --quiet Sparky-Job-Api
  echo "BOOTSTRAP IS DONE in $((SECONDS - start)) seconds"
}

install_rakudo_linux()
{

   # try to use already installed rakudo
   eval $($rakudo_linux_install_prefix/$rakudo_linux_version/scripts/set-env.sh --quiet)

   if raku --version 2>/dev/null; then
      echo "rakudo already installed"
   else
      mkdir -p $rakudo_linux_install_prefix
      chmod a+r -R $rakudo_linux_install_prefix
      rm -rf $rakudo_linux_install_prefix/$rakudo_linux_version.tar.gz
      echo "get $rakudo_linux_tarball ..."
      wget $rakudo_linux_tarball -P $rakudo_linux_install_prefix
      cd $rakudo_linux_install_prefix
      tar -xzf $rakudo_linux_version.tar.gz
      eval $($rakudo_linux_install_prefix/$rakudo_linux_version/scripts/set-env.sh --quiet)
      raku --version
      zef --version
   fi
}

install_sparrow()
{

  if raku -MSparrow6 -e 1 2>/dev/null; then
    echo "Sparrow6 already installed"
  else
    zef install --/test OpenSSL
    zef install --/test JSON::Tiny
    zef install --/test IO::Socket::SSL
    zef install --/test HTTP::Tiny
    zef install --/test MIME::Base64
    zef install --/test File::Directory::Tree
    zef install --/test Data::Dump
    zef install --/test JSON::Fast
    zef install --/test Terminal::ANSIColor
    zef install --/test YAMLish
    zef install --/test Sparrow6
  fi

  zef upgrade --/test Sparrow6

  if raku -MSparky::JobApi -e 1 2>/dev/null; then
    echo "Sparky::JobApi already installed"
  else
    zef install --/test  Sparky::JobApi
  fi

}

# =============================================================================

case "$OS" in
  alpine)
    apk update --wait 120
    apk add --no-cache --wait 120 curl bash
    apk add --no-cache --wait 120 -u --repository=http://dl-cdn.alpinelinux.org/alpine/edge/community zef raku-sparrow6 raku-sparky-job-api
  ;;
  rocky|rhel|red)
    yum -q -y install curl-minimal || yum -q -y install curl
    yum -q -y install bash wget openssl-devel perl-JSON-PP
    if [[ "$OS" == *rocky* ]]; then
      arch=$(uname -m)
      if test "$arch" = "riscv64"; then
        curl -L -s -f  http://sparrowhub.io/riscv/rakupp -o /usr/local/bin/rakupp
        chmod a+x /usr/local/bin/rakupp
        ln -fs /usr/local/bin/rakupp /usr/local/bin/raku
        rakupp install --no-test Sparrow6
        rakupp install --no-test Sparky::JobApi
      else
        install_rakupp
      fi
    else
      install_rakudo_linux
      install_sparrow
    fi
  ;;
  amazon|centos|fedora)
    yum -q -y install curl bash wget openssl-devel perl-JSON-PP
    install_rakudo_linux
    install_sparrow
  ;;
  arch|archlinux)
    pacman -Sy --noconfirm archlinux-keyring
    pacman -Suyy --noconfirm
    pacman -S --needed --noconfirm -q curl bash openssl openssl-1.1
    install_rakudo_linux
    install_sparrow
  ;;
  debian|ubuntu)
    DEBIAN_FRONTEND=noninteractive
    apt-get update -q -o Dpkg::Use-Pty=0
    apt-get install -q -y -o Dpkg::Use-Pty=0 curl bash libssl-dev wget
    arch=$(uname -m)
    if test "$arch" = "riscv64"; then
      curl -L -s -f  http://sparrowhub.io/riscv/rakupp -o /usr/local/bin/rakupp
      chmod a+x /usr/local/bin/rakupp
      ln -fs /usr/local/bin/rakupp /usr/local/bin/raku
      rakupp install --no-test Sparrow6
      rakupp install --no-test Sparky::JobApi
    else
      install_rakudo_linux
      install_sparrow
    fi
  ;;
  fedora)
    dnf -yq install curl bash openssl-devel
    install_rakudo_linux
    install_sparrow
  ;;
  opensuse|opensuse-leap)
    zypper install -y curl wget tar gzip libopenssl-devel
    install_rakudo_linux
    install_sparrow
  ;;
  *)
    printf "Your OS (%s) is not supported\n" "$OS"
    exit 1
esac
