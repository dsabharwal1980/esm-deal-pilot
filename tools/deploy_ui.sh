set -e
S=/workspace/Atlas/esmx/force-app/main/default/uiBundles/esmDealPilot
BUILD=$(date -u +%Y%m%d%H%M%S)
echo "export const BUILD_ID: string = '$BUILD';" > $S/src/buildId.ts
cd $S && npm run build > /tmp/build.log 2>&1 || { tail -20 /tmp/build.log; exit 1; }
R=/workspace/Atlas/nx/ui/force-app/main/default/staticresources && mkdir -p $R
printf '%s' "$BUILD" > $R/EsmDealPilotBuild.resource
printf '<?xml version="1.0" encoding="UTF-8"?>\n<StaticResource xmlns="http://soap.sforce.com/2006/04/metadata"><cacheControl>Private</cacheControl><contentType>text/plain</contentType><description>ESM Deal Pilot app build, so open tabs can offer a reload</description></StaticResource>\n' > $R/EsmDealPilotBuild.resource-meta.xml
D=/workspace/Atlas/nx/ui/force-app/main/default/uiBundles/esmDealPilot
rm -rf $D && mkdir -p $D && cp -r $S/dist $D/ && cp $S/ui-bundle.json $S/esmDealPilot.uibundle-meta.xml $S/package.json $D/
cd /workspace/Atlas/nx/ui && sf project deploy start --target-org YOUR-ORG-ALIAS -d force-app/main/default/uiBundles -d force-app/main/default/staticresources --wait 20 2>&1 | grep -E "^ Status"
