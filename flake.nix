{
  description = "encaje: check a drawing's proportions against its reference; exact rationals, the fit and a bend-frp page, in Bend";

  # bend-frp brings the pinned Bend (2.0.39, with BendTT for --verdict) and
  # the web layer the page is written in
  inputs.bend-frp.url = "github:hhefesto/bend-frp";
  inputs.nixpkgs.follows = "bend-frp/nixpkgs";

  outputs =
    { self, nixpkgs, bend-frp }:
    let
      systems = [ "x86_64-linux" ];
      each = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});
      fs = nixpkgs.lib.fileset;
      src = fs.toSource {
        root = ./.;
        fileset = fs.unions [
          ./Z.bend
          ./Q.bend
          ./Geom.bend
          ./Blob.bend
          ./Flat.bend
          ./Lines.bend
          ./Default.bend
          ./LAWS.bend
          ./PROOF.bend
          ./probe
          ./web
        ];
      };
      # the laws, each checked on its own (all at once: one core each; the
      # whole of PROOF.bend on one core takes over a minute)
      laws = builtins.filter (n: n != "") (
        map (l: builtins.head (builtins.match "law ([a-z_0-9]+):.*" l)) (
          builtins.filter (l: builtins.match "law ([a-z_0-9]+):.*" l != null) (
            nixpkgs.lib.splitString "\n" (builtins.readFile ./LAWS.bend)
          )
        )
      );
      # run `script` in a writable copy of the source, bend-frp beside it
      # (web/App.bend imports ../bend-frp/Web.bend) and bend on PATH
      inSource =
        pkgs: name: inputs: script:
        pkgs.runCommand "encaje-${name}"
          { nativeBuildInputs = [ bend-frp.packages.${pkgs.stdenv.hostPlatform.system}.bend ] ++ inputs; }
          ''
            export HOME=$TMPDIR BEND_NO_TELEMETRY=1
            cp -r ${src} w
            chmod -R u+w w
            cd w
            cp -r ${bend-frp} bend-frp
            chmod -R u+w bend-frp
            ${script}
          '';
    in
    {
      packages = each (
        system: pkgs: rec {
          # the page, bundled: index.html, App.bend (with Z, Q, Geom and
          # bend-frp) compiled to JavaScript, and the shim web/encaje.js
          www = inSource pkgs "www" [ ] ''
            bend web/index.html -o $out
            # the default pictures (the preset buttons read them)
            [ -e $out/default/ref.jpg ] || cp -r web/default $out/default
          '';
          # `encaje [PORT]` serves the page on 127.0.0.1:PORT (8097)
          default = pkgs.writeShellApplication {
            name = "encaje";
            text = ''
              exec ${pkgs.darkhttpd}/bin/darkhttpd ${www} --addr 127.0.0.1 --port "''${1:-8097}" --no-listing
            '';
          };
        }
      );

      checks = each (
        system: pkgs:
        let
          # LAWS.bend and PROOF.bend with only law n (paragraphs are
          # separated by blank lines; the defs stay). The gate is bend's
          # checker (ALL PROOFS CHECK). The kernel (--verdict) is asked too,
          # and its answer kept beside it, not gated on: on the laws that
          # compute with big numbers (the fit's, z_big) BendTT runs out of
          # fuel, which Bend 2.0.39 reports as its own mismatch, not as a
          # false law
          proof =
            n:
            inSource pkgs "law-${n}" [ pkgs.gawk ] ''
              keep() { awk -v RS= -v ORS='\n\n' -v pat="$1" -v want="$2" '{ if (match($0, pat)) { if (index($0, want)) print; } else print }' "$3" > "$3.new" && mv "$3.new" "$3"; }
              keep '(^|\n)law [a-z_0-9]+:' 'law ${n}:' LAWS.bend
              keep '(^|\n)def Laws\\.' 'def Laws.${n}(' PROOF.bend
              grep -q 'law ${n}:' LAWS.bend && grep -q 'def Laws.${n}(' PROOF.bend
              bend PROOF.bend > out 2>&1 || true
              cat out
              grep -q 'ALL PROOFS CHECK' out
              bend PROOF.bend --verdict > verdict 2>&1 || true
              if grep -q 'ALL PROOFS CHECK' verdict; then echo 'checks; kernel: valid' > $out
              elif grep -q 'out of fuel' verdict; then echo 'checks; kernel: out of fuel' > $out
              else cat verdict; exit 1; fi
            '';
          shards = nixpkgs.lib.genAttrs laws proof;
        in
        nixpkgs.lib.mapAttrs' (n: v: nixpkgs.lib.nameValuePair "law-${n}" v) shards
        // {
          # every law, once each shard has
          proofs = pkgs.runCommand "encaje-proofs" { } ''
            ${nixpkgs.lib.concatMapStrings (n: "echo '${n}: '$(head -1 ${shards.${n}}) >> $out\n") laws}
            cat $out
          '';
          # every module checks (types, totality, linearity): all at once,
          # one process a module
          modules = inSource pkgs "modules" [ ] ''
            fs="Z.bend Q.bend Geom.bend Blob.bend Flat.bend Lines.bend Default.bend probe/Fit.bend probe/Outlier.bend probe/Blob.bend probe/Turn.bend probe/Flat.bend probe/Lines.bend probe/Default.bend web/App.bend"
            for f in $fs; do
              ( bend "$f" --check-only > "out.$(echo "$f" | tr / _)" 2>&1 || true ) &
            done
            wait
            for f in $fs; do
              o="out.$(echo "$f" | tr / _)"
              grep -q 'ALL PROOFS CHECK' "$o" || { echo "$f:"; cat "$o"; exit 1; }
            done
            echo "all modules check" > $out
          '';
          # the fit, Q's decimals and square roots, the snap, the turn, the
          # straightening, the lines and the default result's covers against
          # worked values: all at once, one process a probe
          fit = inSource pkgs "fit" [ ] ''
            ps="Fit Outlier Blob Turn Flat Lines Default"
            for p in $ps; do
              ( bend "probe/$p.bend" > "got.$p" 2> "err.$p" || true ) &
            done
            wait
            for p in $ps; do
              diff -u "probe/$p.expected" "got.$p" || { cat "err.$p"; exit 1; }
              cat "got.$p" >> $out
            done
          '';
          inherit (self.packages.${system}) www;
        }
      );
    };
}
