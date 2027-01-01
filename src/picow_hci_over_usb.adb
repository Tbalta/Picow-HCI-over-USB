with CYW43;
with HAL; use HAL;
with Logger;
with RP.Flash;
with Util;
with Bluetooth;
with USB.Device.Bluetooth;
with Picow_Hci_Over_Usb_Config;

procedure Picow_HCI_Over_USB is
   Message : String (1 .. Positive (Util.USB_Serial.RX_Buffer_Size));
   Length  : HAL.UInt32;
begin

   Util.Init_USB_Stack;
   if Picow_Hci_Over_Usb_Config.Enable_Logs then
      Logger.Set_Printer (Util.Print'Access);
   end if;
   -- Logger.Set_Printer (Util.Print'Access);

   CYW43.Init;
   -- CYW43.Set_GPIO (0, 1);

   --  Trigger HCI_To_USB task
   -- Util.USB_Status.Set_Connected (True);

   loop
      Bluetooth.USB_To_HCI_V2;
      Bluetooth.HCI_To_USB_V2;

      -- Bluetooth.USB_To_HCI;

      if Util.USB_Access.Is_Serial_Connected then
         Util.USB_Access.Read_Serial (Message, Length);
         if Length = 0 then
            null;
         elsif Message (1 .. Positive (Length)) = "uid" then
            Logger.Log ("UID:" & RP.Flash.Unique_Id'Image);
         elsif Message (1 .. Positive (Length)) = "status" then
            Bluetooth.Status;
            Logger.Log ("Failed log:" & Util.Log_Failed'Image);
         elsif Message (1 .. Positive (Length)) = "led0" then
            CYW43.Set_GPIO (0, 1);
         elsif Message (1 .. Positive (Length)) = "led0_off" then
            CYW43.Set_GPIO (0, 0);
         elsif Message (1 .. Positive (Length)) = "test_cpu2" then
            Bluetooth.Test_CPU2_Flag := True;
         else
            Logger.Log
              ("Unknown Command: " & Message (1 .. Positive (Length)));
         end if;
      end if;

      delay 0.001;
   end loop;
end Picow_HCI_Over_USB;
