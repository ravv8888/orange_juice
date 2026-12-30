// Gander's FileReferenceList: like Ruffle's, but several files can be chosen.
package flash.net {
    import flash.events.Event;
    import flash.events.EventDispatcher;

    public class FileReferenceList extends EventDispatcher {
        private var _fileList:Array;
        private var _asker:FileReference;

        public function FileReferenceList() {
            var self = this;
            this._asker = new FileReference();
            this._asker.addEventListener(Event.SELECT, function(e:*):void {
                self._fileList = self._asker.files;
                self.dispatchEvent(new Event(Event.SELECT));
            });
            this._asker.addEventListener(Event.CANCEL, function(e:*):void {
                self.dispatchEvent(new Event(Event.CANCEL));
            });
        }

        public function get fileList():Array { return this._fileList; }

        public function browse(typeFilter:Array = null):Boolean {
            this._fileList = [];
            return this._asker.ask(typeFilter, true);
        }
    }
}
