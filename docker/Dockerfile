# LineageOS 15.1 build environment (x86_64 Linux; on Apple Silicon it runs through Rosetta)
FROM --platform=linux/amd64 ubuntu:20.04
ENV DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8 LANG=C.UTF-8
RUN apt-get update && apt-get install -y --no-install-recommends \
      git git-lfs curl ca-certificates gnupg bc bison flex gperf build-essential zip unzip \
      zlib1g-dev libncurses5 libncurses5-dev libtinfo5 libxml2-utils xsltproc libssl-dev \
      dosfstools mtools rsync libc6-i386 lib32z1 lib32stdc++6 gcc-multilib g++-multilib libc6-dev-i386 \
      lib32ncurses5-dev lib32readline-dev squashfs-tools pngcrush schedtool libsdl1.2-dev lz4 lzma imagemagick \
      python2 python3 openjdk-8-jdk procps xxd sudo \
 && ln -sf /usr/bin/python2 /usr/bin/python \
 && sed -i --follow-symlinks 's/TLSv1, TLSv1\.1, //g; s/, TLSv1, TLSv1\.1//g' /usr/lib/jvm/java-8-openjdk-amd64/jre/lib/security/java.security \
 && curl -sSL https://storage.googleapis.com/git-repo-downloads/repo -o /usr/local/bin/repo && chmod a+rx /usr/local/bin/repo \
 && useradd -m -u 1000 -s /bin/bash build && echo 'build ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/build \
 && rm -rf /var/lib/apt/lists/*
USER build
RUN git config --global user.name build && git config --global user.email build@localhost \
 && git config --global color.ui false && git config --global --add safe.directory '*'
ENV JAVA_HOME=/usr/lib/jvm/java-8-openjdk-amd64
WORKDIR /src
