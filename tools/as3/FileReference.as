// Gander's FileReference, in place of Ruffle's: the player only shows the
// dialog, everything a script can see is kept here.
package flash.net {
    import flash.events.Event;
    import flash.events.EventDispatcher;
    import flash.events.ProgressEvent;
    import flash.utils.ByteArray;
    import __ruffle__.stub_method;

    public class FileReference extends EventDispatcher {
        // Set by the player once a file has been chosen.
        private var _chosen:Boolean;
        private var _name:String;
        private var _type:String;
        private var _size:Number;
        private var _created:Date;
        private var _modified:Date;
        private var _bytes:ByteArray;
        private var _files:Array;
        private var _loaded:Boolean;

        public function FileReference() {}

        private function need():void {
            if (!this._chosen) {
                Error.throwError(Error, 2037);
            }
        }

        public function get creationDate():Date { this.need(); return this._created; }
        public function get creator():String { return null; }
        public function get data():ByteArray {
            if (!this._loaded || !this._bytes) {
                return null;
            }
            var copy:ByteArray = new ByteArray();
            copy.writeBytes(this._bytes);
            copy.position = 0;
            return copy;
        }
        [API("661")]
        public function get extension():String { return this.type ? this.type.slice(1) : null; }
        public function get modificationDate():Date { this.need(); return this._modified; }
        public function get name():String { this.need(); return this._name; }
        public function get size():Number { this.need(); return this._size; }
        public function get type():String { this.need(); return this._type; }

        public function browse(typeFilter:Array = null):Boolean {
            return this.ask(typeFilter, false);
        }

        internal function ask(typeFilter:Array, many:Boolean):Boolean {
            var list:String = "";
            if (typeFilter) {
                for (var i:int = 0; i < typeFilter.length; i++) {
                    var f:FileFilter = typeFilter[i] as FileFilter;
                    if (!f || !f.description || !f.extension) {
                        Error.throwError(ArgumentError, 2097);
                    }
                    list += f.description + "\t" + f.extension + "\n";
                }
            }
            return this.dialog(false, many, list, "");
        }

        internal function get files():Array { return this._files; }

        private native function dialog(save:Boolean, many:Boolean, filters:String, name:String):Boolean;

        public function cancel():void {}

        public function download(request:URLRequest, defaultFileName:String = null):void {
            stub_method("flash.net.FileReference", "download");
        }

        public function load():void {
            this.need();
            this._loaded = false;
            this.dispatchEvent(new Event("open"));
            this.dispatchEvent(new ProgressEvent("progress", false, false, 0, this._size));
            this.dispatchEvent(new Event("open"));
            this.dispatchEvent(new ProgressEvent("progress", false, false, this._size, this._size));
            this._loaded = true;
            this.dispatchEvent(new Event("complete"));
        }

        [API("681")]
        public function requestPermission():void {}

        public function save(data:*, defaultFileName:String = null):void {
            if (data == null) {
                // Yes, this is the error that Flash throws
                throw new ArgumentError("data");
            }
            var bytes:ByteArray = new ByteArray();
            if (data is ByteArray) {
                bytes.writeBytes(data);
            } else if (data is XML) {
                bytes.writeUTFBytes(data.toXMLString());
            } else {
                bytes.writeUTFBytes(data);
            }
            this._loaded = false;
            this._bytes = bytes;
            if (!this.dialog(true, false, "", defaultFileName ? defaultFileName : "")) {
                Error.throwError(Error, 2174);
            }
        }

        public function upload(request:URLRequest, uploadDataFieldName:String = "Filedata", testUpload:Boolean = false):void {
            stub_method("flash.net.FileReference", "upload");
        }

        [API("681")]
        public function uploadUnencoded(request:URLRequest):void {
            stub_method("flash.net.FileReference", "uploadUnencoded");
        }
    }
}
